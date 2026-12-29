#!/usr/bin/env node
// Report files that a work unit left outside the local folder of the main clone (#437).
// Rule: skills/vl-handoff/references/local-files.md. This script reads git state and
// the file names in a given host scratch folder, and prints paths. It deletes, moves
// and copies nothing, and it reads no file content other than the Repo config.
// Usage: node local-leftovers.mjs [worktree ...] [--host-scratch <folder>] [--claude-worktree-worker]
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

/**
 * Known build output: the one definition for vl-finish-feature and vl-prune.
 * An ignored path is known build output when one of its segments has one of these
 * names or ends with one of these suffixes. Each other ignored path is reported.
 */
export const KNOWN_BUILD_OUTPUT = {
  names: [
    "node_modules", ".next", "next-env.d.ts", "dist", ".turbo", ".eslintcache",
    "bin", "obj", "__pycache__", ".venv", ".pytest_cache", ".mypy_cache", ".ruff_cache",
  ],
  suffixes: [".tsbuildinfo", ".egg-info", ".pyc"],
};

/** Locations that this check cannot see. The report always names them. */
export const NOT_CHECKED =
  "the user profile, Temp, the scratch folder of the host and each other folder outside the main clone and the given worktrees";
/** The same limit when the check saw the given host scratch folder. */
export const NOT_CHECKED_WITH_SCRATCH =
  "the user profile, Temp and each other folder outside the main clone, the given worktrees and the given host scratch folder";

const CONFIG = "docs/project-tracking/GITHUB-PROJECTS.md";

export function isKnownBuildOutput(relativePath) {
  return relativePath.split("/").filter(Boolean).some(segment =>
    KNOWN_BUILD_OUTPUT.names.includes(segment) || KNOWN_BUILD_OUTPUT.suffixes.some(suffix => segment.endsWith(suffix)));
}

/** Folder name from the optional `Local folder` row of the Repo config. Empty or no row gives `local`. */
export function localFolderName(configText) {
  const row = /^\|\s*\*{0,2}Local folder\*{0,2}\s*\|([^|]*)\|/m.exec(configText ?? "");
  const name = (row?.[1] ?? "").trim().replace(/`/g, "").replace(/\\/g, "/").replace(/^(\.?\/)+/, "").replace(/\/+$/, "");
  return name === "" ? "local" : name;
}

// --no-optional-locks: `git status` then writes no index refresh.
const git = (cwd, ...args) => execFileSync("git", ["--no-optional-locks", "-C", cwd, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
const real = p => { try { return fs.realpathSync.native(p); } catch { return path.resolve(p); } };
const key = p => { const full = path.resolve(p); return process.platform === "win32" ? full.toLowerCase() : full; };
const contains = (parent, child) => key(child) === key(parent) || key(child).startsWith(key(parent) + path.sep);

/** Untracked (`??`) and ignored (`!!`) entries of one checkout. Git gives a folder as one entry. */
function entries(checkout) {
  const fields = git(checkout, "status", "--porcelain=v1", "-z", "--ignored=matching").split("\0");
  const found = [];
  for (let i = 0; i < fields.length; i++) {
    const code = fields[i].slice(0, 2);
    if (code.includes("R") || code.includes("C")) i++; // a rename or copy has a second path field
    else if (code === "??" || code === "!!") found.push({ ignored: code === "!!", relative: fields[i].slice(3) });
  }
  return found;
}

/** Ignored files that `.worktreeinclude` lists: settings that a host copies into each worktree. */
function copiedSettings(checkout) {
  if (!fs.existsSync(path.join(checkout, ".worktreeinclude"))) return new Set();
  return new Set(git(checkout, "ls-files", "-z", "--others", "--ignored", "--exclude-from=.worktreeinclude").split("\0").filter(Boolean));
}

function scan(checkout, location, skip) {
  const copied = copiedSettings(checkout);
  const leftovers = [];
  let buildOutput = 0;
  for (const { ignored, relative } of entries(checkout)) {
    const absolute = path.resolve(checkout, relative);
    if (skip(absolute)) continue;
    const shown = relative.endsWith("/") ? absolute + path.sep : absolute; // a folder keeps its separator
    if (ignored && isKnownBuildOutput(relative)) { buildOutput++; continue; }
    const isCopied = [...copied].some(file => file === relative || (relative.endsWith("/") && file.startsWith(relative)));
    const kind = !ignored ? "untracked" : isCopied ? "ignored, listed in .worktreeinclude" : "ignored";
    leftovers.push({ location, kind, path: shown });
  }
  return { leftovers, buildOutput };
}

/** A path for a report that can go into a public comment: no user name from the profile folder. */
function withoutProfile(full) {
  const home = real(os.homedir());
  if (!contains(home, full)) return full;
  return (process.platform === "win32" ? "%USERPROFILE%" : "~") + full.slice(home.length);
}

const reason = error => error.code === "ENOENT" ? "does not exist"
  : error.code === "ENOTDIR" ? "is not a folder" : `cannot be read: ${error.code}`;

/**
 * File names below the host scratch folder. A link is one entry and is not followed.
 * `seen` is false when the check could not read the folder itself.
 */
function scratchFiles(given) {
  const found = { seen: false, files: [], unread: [] };
  if (!given) {
    found.unread.push("the host scratch folder (no path given)");
    return found;
  }
  const top = real(given);
  const walk = folder => {
    let list;
    try {
      list = fs.readdirSync(folder, { withFileTypes: true });
    } catch (error) {
      found.unread.push(`${withoutProfile(folder)} (host scratch; ${reason(error)})`);
      return;
    }
    if (folder === top) found.seen = true;
    for (const entry of list) {
      const full = path.join(folder, entry.name);
      if (entry.isDirectory()) walk(full);
      else found.files.push(withoutProfile(full));
    }
  };
  walk(top);
  return found;
}

/**
 * Report for the given worktrees and their main clone.
 * `notChecked` names each location that the check did not see.
 * `hostScratch` is the scratch folder that the host gave the session. Each file there is a
 * leftover, except for a Claude Code worker in an isolated worktree (`worktreeWorker`):
 * the rule permits that folder to this worker, so its files go to `scratch`.
 */
export function report(worktrees, { hostScratch, worktreeWorker = false } = {}) {
  // A given path can be an orphan folder or can be gone. The current folder is the last anchor.
  const commonDir = folder => { try { return git(folder, "rev-parse", "--path-format=absolute", "--git-common-dir").trim(); } catch { return ""; } };
  const first = [...worktrees.map(real), process.cwd()].find(commonDir);
  if (!first) throw new Error("no given path and not the current folder is in a git repository");
  const mainClone = path.resolve(path.dirname(commonDir(first)));
  const configFile = [first, mainClone].map(root => path.join(root, CONFIG)).find(file => fs.existsSync(file));
  const localFolder = localFolderName(configFile ? fs.readFileSync(configFile, "utf8") : "");
  const localPath = path.join(mainClone, localFolder);
  const registered = git(mainClone, "worktree", "list", "--porcelain").split("\n")
    .filter(line => line.startsWith("worktree ")).map(line => path.resolve(line.slice(9)));

  const result = { mainClone, localFolder, leftovers: [], scratch: [], buildOutput: 0, notChecked: [NOT_CHECKED] };
  const add = part => { result.leftovers.push(...part.leftovers); result.buildOutput += part.buildOutput; };

  for (const given of worktrees.map(real)) {
    if (key(given) === key(mainClone)) continue;
    let top = "";
    try { top = path.resolve(git(given, "rev-parse", "--show-toplevel").trim()); } catch { /* not a checkout */ }
    if (key(top) !== key(given)) { result.notChecked.push(`${given} (not the top folder of a git worktree)`); continue; }
    add(scan(given, "worktree", () => false));
  }
  // The local folder is the correct place. A registered worktree is reported by its own scan.
  add(scan(mainClone, "main clone", absolute =>
    contains(localPath, absolute) || registered.some(tree => key(tree) !== key(mainClone) && contains(absolute, tree))));
  if (hostScratch !== undefined) {
    const { seen, files, unread } = scratchFiles(hostScratch);
    if (worktreeWorker) result.scratch.push(...files);
    else result.leftovers.push(...files.map(file => ({ location: "host scratch", kind: "file", path: file })));
    if (seen) result.notChecked[0] = NOT_CHECKED_WITH_SCRATCH;
    result.notChecked.push(...unread);
  }
  return result;
}

export function format(result) {
  const lines = [`local-leftovers | main clone ${result.mainClone} | local folder ${result.localFolder}/`];
  for (const item of result.leftovers) lines.push(`LEFTOVER | ${item.location} | ${item.kind} | ${item.path}`);
  for (const file of result.scratch) lines.push(`SCRATCH | host scratch | file | ${file}`);
  for (const place of result.notChecked) lines.push(`NOT CHECKED | ${place}`);
  lines.push(`${result.leftovers.length} leftover paths · ${result.buildOutput} known build output entries not listed`);
  if (result.leftovers.some(item => item.location === "main clone")) lines.push("A main clone entry can belong to another session.");
  return lines.join("\n");
}

/** Each argument that is not an option is a worktree path. An option without a value gives "". */
function parseArguments(args) {
  const worktrees = [];
  const options = {};
  for (let i = 0; i < args.length; i++) {
    if (args[i] === "--claude-worktree-worker") options.worktreeWorker = true;
    else if (args[i] === "--host-scratch") options.hostScratch = args[i + 1]?.startsWith("--") ? "" : args[++i] ?? "";
    else worktrees.push(args[i]);
  }
  return { worktrees, options };
}

// Compare real paths: an installed skill folder can be a link, and `argv[1]` then names the link (#456).
if (process.argv[1] && real(process.argv[1]) === real(fileURLToPath(import.meta.url))) {
  try {
    const { worktrees, options } = parseArguments(process.argv.slice(2));
    console.log(format(report(worktrees.length ? worktrees : [git(".", "rev-parse", "--show-toplevel").trim()], options)));
  } catch (error) {
    console.error(`STOP: local-leftovers did not run: ${error.message}`);
    process.exit(1);
  }
}
