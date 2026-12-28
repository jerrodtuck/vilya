#!/usr/bin/env node
// Create the folder set of the local folder in the main clone (#438).
// The layout is the table "The subfolders" of ../references/local-files.md; this script keeps no
// second list. It creates what is absent and changes no folder or file that exists. It adds nothing
// to git. Usage: node local-layout.mjs [path in the repository]
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { localFolderName } from "../../vl-finish-feature/scripts/local-leftovers.mjs";

const RULE_FILE = fileURLToPath(new URL("../references/local-files.md", import.meta.url));
const RULE_URL = "https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/local-files.md";
const CONFIG = "docs/project-tracking/GITHUB-PROJECTS.md";
const REVISION = /^Layout revision: ([0-9a-f]{12})$/m;

/** Rows of the layout table. A row that this cannot read is an error, not a folder left out. */
export function layoutRows(ruleText) {
  const section = ruleText.replaceAll("\r\n", "\n").split("\n## The subfolders\n")[1]?.split("\n## ")[0] ?? "";
  const table = section.split("\n").filter(line => line.startsWith("|")).slice(2); // header and separator
  if (table.length === 0) throw new Error("the rule file has no table in the section \"The subfolders\"");
  return table.map(line => {
    const row = /^\|\s*`local\/([^`]+)`\s*\|(.*)\|\s*$/.exec(line);
    const folder = row?.[1].split("/")[0] ?? "";
    if (!/^[A-Za-z0-9_-][A-Za-z0-9._-]*$/.test(folder)) throw new Error(`cannot read this layout row of the rule file: ${line}`);
    return { folder, rest: row[1], content: row[2].trim() };
  });
}

const revisionOf = rows =>
  createHash("sha256").update(rows.map(row => `${row.rest}|${row.content}`).join("\n")).digest("hex").slice(0, 12);

export function readme(name, rows) {
  return [
    `# ${name}/`,
    "",
    "Local files that do not belong in git. This folder is in the main clone only.",
    `Rule: ${RULE_URL}`,
    "",
    "| Folder | Content |",
    "| --- | --- |",
    ...rows.map(row => `| \`${name}/${row.rest}\` | ${row.content} |`),
    "",
    "This file was generated from the rule. The rule is the only source.",
    `Layout revision: ${revisionOf(rows)}`,
    "",
  ].join("\n");
}

const git = (cwd, ...args) => execFileSync("git", ["-C", cwd, ...args], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });

/** The main clone of `start` and the name of its local folder. */
function locate(start) {
  const gitFolder = path.resolve(git(start, "rev-parse", "--path-format=absolute", "--git-common-dir").trim());
  if (path.basename(gitFolder) !== ".git") throw new Error(`no main clone: the git folder is ${gitFolder}`);
  const mainClone = path.dirname(gitFolder);
  const configFile = [mainClone, git(start, "rev-parse", "--show-toplevel").trim()]
    .map(root => path.join(root, CONFIG)).find(file => fs.existsSync(file));
  const name = localFolderName(configFile ? fs.readFileSync(configFile, "utf8") : "");
  if (path.isAbsolute(name) || name.split("/").includes("..")) throw new Error(`the Local folder row leaves the main clone: ${name}`);
  return { mainClone, name };
}

/** `git check-ignore` exits 1 for a path that git does not ignore. Each other failure is an error. */
function isIgnored(mainClone, relative) {
  try {
    git(mainClone, "check-ignore", "-q", "--", relative);
    return true;
  } catch (error) {
    if (error.status === 1) return false;
    throw error;
  }
}

/** Limit a folder that this run created to the owner, SYSTEM and Administrators. */
function limitAccess(folder) {
  if (process.platform !== "win32") return fs.chmodSync(folder, 0o700);
  // Full paths and SIDs: another whoami can be first on PATH, and account names follow the language.
  const system32 = path.join(process.env.SystemRoot ?? "C:\\Windows", "System32");
  const run = (tool, args) => execFileSync(path.join(system32, tool), args, { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
  const user = /S-1-[0-9-]+/.exec(run("whoami.exe", ["/user", "/fo", "csv", "/nh"]))?.[0];
  if (!user) throw new Error("cannot read the identity of the current user");
  run("icacls.exe", [folder, "/inheritance:r", "/grant:r",
    ...[user, "S-1-5-18", "S-1-5-32-544"].map(sid => `*${sid}:(OI)(CI)F`)]);
}

/** Create one folder. False when it exists; a file in its place is an error. */
function createFolder(folder) {
  if (fs.existsSync(folder)) {
    if (!fs.statSync(folder).isDirectory()) throw new Error(`not a folder: ${folder}`);
    return false;
  }
  fs.mkdirSync(folder, { recursive: true });
  return true;
}

function createPrivate(folder) {
  if (!createFolder(folder)) return ["EXISTS", "its access was not checked"];
  try {
    limitAccess(folder);
  } catch (error) {
    fs.rmdirSync(folder); // empty and made just now; left in place, a later run would not limit it
    throw error;
  }
  return ["CREATED", "access limited"];
}

function createReadme(file, name, rows) {
  try {
    fs.writeFileSync(file, readme(name, rows), { flag: "wx" });
    return ["CREATED"];
  } catch (error) {
    if (error.code !== "EEXIST") throw error;
  }
  const found = REVISION.exec(fs.readFileSync(file, "utf8").replaceAll("\r\n", "\n"))?.[1];
  if (!found) return ["EXISTS", "it has no layout revision; not compared with the rule"];
  return found === revisionOf(rows) ? ["EXISTS"] : ["EXISTS", "it is older than the rule; not replaced"];
}

/** Lines of the report. `say` receives each line, so lines before an error stay visible. */
export function createLayout(start, say, ruleText = fs.readFileSync(RULE_FILE, "utf8")) {
  const rows = layoutRows(ruleText);
  const { mainClone, name } = locate(start);
  say(`local-layout | main clone ${mainClone} | local folder ${name}/`);
  const folders = [...new Set(rows.map(row => row.folder))].map(folder => `${name}/${folder}/`);
  const items = [`${name}/`, ...folders, `${name}/README.md`];
  // resolve drops the final "/": on Linux, a file at "<path>/" reads as absent.
  const targetOf = item => path.resolve(mainClone, item);

  const visible = items.filter(item => !isIgnored(mainClone, item));
  if (visible.length) {
    const reason = `git does not ignore ${visible[0]}; the line /${name}/ is absent from .gitignore`;
    for (const item of items) say(`${fs.existsSync(targetOf(item)) ? "EXISTS" : "NOT CREATED"} | ${item} | ${reason}`);
    return;
  }
  for (const item of items) {
    const target = targetOf(item);
    const [state, note] = item.endsWith("README.md") ? createReadme(target, name, rows)
      : item === `${name}/private/` ? createPrivate(target)
        : [createFolder(target) ? "CREATED" : "EXISTS"];
    say([state, item, note].filter(Boolean).join(" | "));
  }
}

// Real paths: an installed skill folder is often a link, and Node resolves the link for the module only.
if (process.argv[1] && fs.realpathSync(process.argv[1]) === fs.realpathSync(fileURLToPath(import.meta.url))) {
  try {
    createLayout(process.argv[2] ?? process.cwd(), line => console.log(line));
  } catch (error) {
    console.log(`STOP | local-layout | ${error.message.trim()}`);
    process.exit(1);
  }
}
