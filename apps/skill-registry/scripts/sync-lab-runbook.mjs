// Copy the canonical lab runbook into the app so Railway/Nixpacks (and any
// non-monorepo start) can render /lab without ../../docs path luck (#430).
// Mirrors sync-github-projects-template.mjs: same reason, same shape.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const appRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const source = path.resolve(appRoot, "../../docs/lab/RUNBOOK.md");
const destDir = path.join(appRoot, "content", "lab");
const dest = path.join(destDir, "RUNBOOK.md");

if (!fs.existsSync(source)) {
  if (fs.existsSync(dest)) {
    console.log(
      `sync-lab-runbook: source missing; keeping bundled ${path.relative(appRoot, dest)}`
    );
    process.exit(0);
  }
  console.error(`sync-lab-runbook: missing ${source} and no bundled copy at ${dest}`);
  process.exit(1);
}

fs.mkdirSync(destDir, { recursive: true });
fs.copyFileSync(source, dest);
console.log(
  `sync-lab-runbook: ${path.relative(appRoot, source)} → ${path.relative(appRoot, dest)}`
);
