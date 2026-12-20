import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { mergeConfig } from "./github-projects-config";
import { usualFill } from "./github-projects-defaults";
import { generateSlim } from "./github-projects-generate";
import { parseConfig } from "./github-projects-parse";
import { GithubProjectsTool } from "./github-projects-tool";

// The real jerrodtuck/tirith-engine row, read from its default branch on 2026-12-20 (#379).
const TIRITH_ENGINE_ROW =
  "| **Merge authorization** | Standing for `tests-only` PRs that pass the gates in the entry. All other routing goes to the operator through `/vl-merge-pr`. | `2026-10-17 — Standing merge authorization for tests-only PRs` (#1); Vilya request vilya#379 |";

const repoConfig = (...rows: string[]) => [
  "## Repo config",
  "| Key | Value | How to get it |",
  "|-----|-------|---------------|",
  "| **Stack** | `nextjs` | the repo's framework |",
  ...rows,
  "",
].join("\n");

const regenerate = (markdown: string) => {
  const parsed = parseConfig(markdown);
  return generateSlim(mergeConfig(parsed, usualFill(parsed)));
};

describe("merge authorization config (#379)", () => {
  it("T2a: keeps a recorded row exactly through parse, generate and parse", () => {
    const recorded = parseConfig(repoConfig(TIRITH_ENGINE_ROW)).mergeAuthorization;
    expect(recorded).toBe(
      "Standing for `tests-only` PRs that pass the gates in the entry. All other routing goes to the operator through `/vl-merge-pr`."
    );
    const output = regenerate(repoConfig(TIRITH_ENGINE_ROW));
    expect(parseConfig(output).mergeAuthorization).toBe(recorded);
    expect(regenerate(output)).toBe(output);
  });

  it("T2b: never writes a value for a config without the row", () => {
    const output = regenerate(repoConfig());
    expect(parseConfig(output).mergeAuthorization).toBe("");
    expect(output).toMatch(/^\| \*\*Merge authorization\*\* \| {2}\|/m);
  });

  it("T2c: shows the field in the Setup tool and says that it is never a default", () => {
    const html = renderToStaticMarkup(<GithubProjectsTool canonMarkdown={null} />);
    expect(html).toContain('aria-label="Merge authorization"');
    expect(html).toContain("Merge authorization is an operator decision, never a default.");
  });
});
