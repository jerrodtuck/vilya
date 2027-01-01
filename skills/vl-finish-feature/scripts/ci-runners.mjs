#!/usr/bin/env node
// Report each `runs-on` in the workflow files that a branch changes (#450).
// Rule: skills/vl-handoff/references/ci-runners.md. This script reads git state, the
// changed workflow files and the repository visibility. It changes nothing and decides
// no approval. It reads YAML by line with no dependency, so each form that it does not
// know is `NOT CHECKED`. A wrong `SELF-HOSTED` line hides a hosted runner.
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HOSTED_LABEL = /^(ubuntu|windows|macos)-(latest|slim|\d+(\.\d+)?)(-[a-z0-9]+)*$/i;
const KEY = /^("[^"]*"|'[^']*'|[^\s"'#\[\]{}&*!|>%@`-][^:]*?|-[^\s:][^:]*?)\s*:(\s+(.*))?$/;
const RUNS_ON = /\bruns-on["']?\s*:/;
// The indicator is the whole value. A shell line that ends in `|` does not open a block.
const BLOCK_SCALAR = /^(-\s+)*(("[^"]*"|'[^']*'|[^:"']+):\s+)?([&!]\S+\s+)?[|>][0-9+-]*$/;

/** Remove a trailing comment. A `#` inside quotes stays. */
function uncomment(text) {
  let quote = "";
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quote) { if (c === quote) quote = ""; }
    else if ((c === '"' || c === "'") && (i === 0 || /[\s\[{,:]/.test(text[i - 1]))) quote = c;
    else if (c === "#" && (i === 0 || /\s/.test(text[i - 1]))) return text.slice(0, i).trimEnd();
  }
  return text.trimEnd();
}

/** Lines that carry YAML structure: no blank line, comment or block scalar content. */
function structure(text) {
  const lines = [];
  let block = -1; // indent of the node that owns the open block scalar
  for (const [index, raw] of text.replace(/^\uFEFF/, "").split(/\r?\n/).entries()) {
    const indent = raw.length - raw.trimStart().length;
    if (raw.trim() === "") continue;
    if (block >= 0 && indent > block) continue;
    block = -1;
    const body = uncomment(raw.trimStart());
    if (body === "") continue;
    lines.push({ n: index + 1, indent, text: body, tab: raw.slice(0, indent).includes("\t") });
    if (BLOCK_SCALAR.test(body)) block = indent + (/^(-\s+)*/.exec(body)[0].length);
  }
  return lines;
}

function keyOf(line) {
  const match = KEY.exec(line.text);
  return match ? { key: match[1].replace(/^(["'])(.*)\1$/, "$2"), value: (match[3] ?? "").trim() } : null;
}

/** A literal label, or null for each value that this script cannot resolve. */
function label(text) {
  const quoted = /^"([^"\\]*)"$|^'([^']*)'$/.exec(text);
  const value = quoted ? (quoted[1] ?? quoted[2]) : text;
  if (!quoted && /^[&*!|>%@`"'\[\]{}-]|:\s|:$/.test(text)) return null;
  return value === "" || value.includes("${{") ? null : value;
}

/** A scalar or a one-line list. Null when one part cannot be resolved. */
function inlineLabels(value) {
  if (!value.startsWith("[")) { const one = label(value); return one === null ? null : [one]; }
  if (!value.endsWith("]")) return null;
  const inner = value.slice(1, -1).trim().replace(/,$/, "");
  const all = inner.split(",").map(part => label(part.trim()));
  return inner === "" || all.includes(null) ? null : all;
}

/** A block list: each line is one `- label` at the same indent. */
function listLabels(lines) {
  if (!lines.length) return null;
  const all = lines.map(line => line.indent === lines[0].indent && line.text.startsWith("- ")
    ? label(line.text.slice(2).trim()) : null);
  return all.includes(null) ? null : all;
}

/** Labels of one `runs-on`: a scalar, a list, or a `group` / `labels` mapping. */
function runsOnLabels(value, children) {
  if (value !== "") return children.length ? null : inlineLabels(value);
  if (children[0]?.text.startsWith("- ")) return listLabels(children);
  // Mapping: only `labels` decides. A runner group alone can hold hosted runners.
  const at = children.findIndex(line => line.indent === children[0].indent && keyOf(line)?.key === "labels");
  if (at < 0) return null;
  const own = keyOf(children[at]).value;
  const rest = children.slice(at + 1);
  const next = rest.findIndex(line => line.indent <= children[at].indent && !line.text.startsWith("- "));
  const nested = next < 0 ? rest : rest.slice(0, next);
  if (own !== "") return nested.length ? null : inlineLabels(own);
  return listLabels(nested);
}

function classify(labels) {
  if (labels?.some(one => one.toLowerCase() === "self-hosted")) return "SELF-HOSTED";
  if (labels?.some(one => HOSTED_LABEL.test(one))) return "HOSTED";
  return "NOT CHECKED";
}

/** The lines after `lines[at]` that belong to it. A list can start at the indent of its key. */
function childrenOf(lines, at) {
  const own = lines[at];
  const found = [];
  const flush = keyOf(own)?.value === "" && lines[at + 1]?.indent === own.indent && lines[at + 1].text.startsWith("- ");
  for (const line of lines.slice(at + 1)) {
    if (line.indent < own.indent || (line.indent === own.indent && !(flush && line.text.startsWith("- ")))) break;
    found.push(line);
  }
  return found;
}

/** One entry for each `runs-on` of one workflow file, and for each job that has none. */
export function runners(text) {
  const lines = structure(text);
  const entries = [];
  const read = new Set();
  const add = (job, kind, value) => entries.push({ job, kind, value });

  if (lines.some(line => line.tab)) return [{ job: "-", kind: "NOT CHECKED", value: "tab indentation; the file was not read" }];
  const jobsAt = lines.findIndex(line => line.indent === 0 && keyOf(line)?.key === "jobs");
  const jobs = jobsAt < 0 ? [] : childrenOf(lines, jobsAt);
  if (!jobs.length || keyOf(lines[jobsAt]).value !== "") add("-", "NOT CHECKED", "no jobs block that this script can read");

  for (const [at, line] of jobs.entries()) {
    if (line.indent !== jobs[0].indent) continue;
    const head = keyOf(line);
    const name = head?.key ?? line.text;
    const body = childrenOf(jobs, at);
    if (!head || head.value !== "" || !body.length) { add(name, "NOT CHECKED", "job form that this script cannot read"); continue; }
    let found = false;
    for (const [index, child] of body.entries()) {
      if (child.indent !== body[0].indent) continue;
      const pair = keyOf(child);
      if (pair?.key === "uses") { found = true; add(name, "NOT CHECKED", `calls ${pair.value}; no runs-on here`); }
      if (pair?.key === "<<") add(name, "NOT CHECKED", "merge key");
      if (pair?.key !== "runs-on") continue;
      found = true;
      const nested = childrenOf(body, index);
      const labels = runsOnLabels(pair.value, nested);
      const shown = labels?.join(", ") ?? [pair.value, ...nested.map(each => each.text)].join(" ").trim();
      add(name, classify(labels), shown || "(empty)");
      for (const each of [child, ...nested]) read.add(each.n);
    }
    if (!found) add(name, "NOT CHECKED", "no runs-on found");
  }
  // The net: a `runs-on` that the job walk did not read is named, never dropped.
  for (const line of lines) {
    if (!read.has(line.n) && RUNS_ON.test(line.text)) add("-", "NOT CHECKED", `line ${line.n} not read: ${line.text}`);
  }
  return entries;
}

const git = (cwd, ...args) => execFileSync("git", ["--no-optional-locks", "-C", cwd, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
const real = p => { try { return fs.realpathSync.native(p); } catch { return path.resolve(p); } };

/** `gh repo view`. Null when the command gives no result. */
export function ghRepository(cwd) {
  try {
    return JSON.parse(execFileSync("gh", ["repo", "view", "--json", "visibility,defaultBranchRef"],
      { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], timeout: 30_000 }));
  } catch { return null; }
}

/**
 * Report for one worktree. `repository` reads the host data; tests replace it.
 * With no changed workflow file, it is called only when git has no default branch.
 */
export function report(worktree, repository = ghRepository) {
  const top = git(worktree, "rev-parse", "--show-toplevel").trim();
  let host;
  const hostData = () => (host === undefined ? (host = repository(top)) : host);
  let base = "";
  try { base = git(top, "symbolic-ref", "refs/remotes/origin/HEAD").trim(); }
  catch {
    const name = hostData()?.defaultBranchRef?.name;
    if (name) base = `refs/remotes/origin/${name}`;
  }
  if (!base) throw new Error("the default branch of origin is not known");
  const from = git(top, "merge-base", "HEAD", base).trim();
  // The working tree against the merge base, and each new file that git does not track.
  const changed = [
    ...git(top, "diff", "--name-only", "-z", "--no-renames", "--diff-filter=d", from, "--", ".github/workflows").split("\0"),
    ...git(top, "ls-files", "-z", "--others", "--exclude-standard", "--", ".github/workflows").split("\0"),
  ];
  const files = [...new Set(changed)].filter(file => /^\.github\/workflows\/[^/]+\.ya?ml$/i.test(file)).sort();
  if (!files.length) return { files, visibility: null, entries: [] };
  const visibility = hostData()?.visibility?.toUpperCase() || null;
  const entries = files.flatMap(file => runners(fs.readFileSync(path.join(top, file), "utf8")).map(entry => ({ file, ...entry })));
  return { files, visibility, entries };
}

export function format(result) {
  if (!result.files.length) return "ci-runners | no changed workflow file";
  const lines = [`ci-runners | visibility ${result.visibility ?? "not known"} | ${result.files.length} changed workflow files`];
  if (result.visibility === "PUBLIC") lines.push("PUBLIC | a hosted runner is correct here; no HOSTED line makes the change not ready");
  if (!result.visibility) lines.push("NOT CHECKED | repository visibility | not known, so treat the repository as not public");
  for (const item of result.entries) {
    lines.push(`${item.kind} | ${item.file} | job ${item.job} | ${item.value}`);
    if (result.visibility === "PUBLIC" && item.kind === "SELF-HOSTED") {
      lines.push(`SELF-HOSTED IN PUBLIC | ${item.file} job ${item.job} | not ready: a public repository keeps hosted runners`);
    }
  }
  return lines.join("\n");
}

// Compare real paths: an installed skill folder can be a link, and `argv[1]` then names the link (#456).
if (process.argv[1] && real(process.argv[1]) === real(fileURLToPath(import.meta.url))) {
  try {
    console.log(format(report(process.argv[2] ?? ".")));
  } catch (error) {
    console.error(`STOP: ci-runners did not run: ${error.message}`);
    process.exit(1);
  }
}
