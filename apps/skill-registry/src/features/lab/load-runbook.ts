// Feature slice: lab — load the lab runbook (server I/O, #430).
// docs/lab/RUNBOOK.md is the one source. The bundled copy in content/lab/ ships
// with the app, so a deploy without the monorepo still renders the same text.
import fs from "node:fs";
import path from "node:path";

function runbookPaths(cwd: string = process.cwd()): string[] {
  return [
    path.join(cwd, "content", "lab", "RUNBOOK.md"),
    path.join(cwd, "../../docs/lab/RUNBOOK.md"),
  ];
}

/** The runbook Markdown, or null if no copy is available at runtime. */
export function loadLabRunbook(cwd: string = process.cwd()): string | null {
  for (const filePath of runbookPaths(cwd)) {
    if (fs.existsSync(filePath)) return fs.readFileSync(filePath, "utf8");
  }
  return null;
}
