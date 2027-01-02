// Test support (#465): finds a limit list that a page copied from the grant rule.
import fs from "node:fs";
import path from "node:path";

const MERGE_CLASSES = ["tests-only", "local-smoke", "live-only"];

/** The items of "Fixed gates" in the operator grant rule, without their lead words. */
export function fixedGateItems(): string[] {
  const rule = fs.readFileSync(
    path.resolve(process.cwd(), "../../skills/vl-orch-codex/references/operator-grant.md"),
    "utf8"
  );
  const section = rule.split("## Fixed gates")[1]?.split("\n## ")[0] ?? "";
  return [...section.matchAll(/^- (?:An action that )?([^.,\r\n]+)/gm)].map((m) => m[1]);
}

/** Fixed-gate items and merge classes that the markup repeats. */
export function copiedLimits(html: string): string[] {
  // The config row name has the words of one gate. It names a row, not a limit.
  const text = html
    .replace(/<[^>]*>/g, "")
    .replaceAll("Merge deploys to production", "")
    .toLowerCase();
  return [...fixedGateItems(), ...MERGE_CLASSES].filter((item) => text.includes(item.toLowerCase()));
}
