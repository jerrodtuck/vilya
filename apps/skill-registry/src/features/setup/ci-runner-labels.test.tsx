import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { configChecklist, mergeConfig } from "./github-projects-config";
import { usualFill } from "./github-projects-defaults";
import { generateSlim } from "./github-projects-generate";
import { parseConfig } from "./github-projects-parse";
import { GithubProjectsTool, overridesToPartial } from "./github-projects-tool";

const repoConfig = (...rows: string[]) => [
  "## Repo config",
  "| Key | Value | How to get it |",
  "|-----|-------|---------------|",
  "| **Stack** | `nextjs` | the repo's framework |",
  ...rows,
  "| Default branch | `master` | `git remote show origin` |",
  "",
].join("\n");

const labelsRow = (cell: string) => `| **CI runner labels** | ${cell} | optional |`;

const regenerate = (markdown: string) => {
  const parsed = parseConfig(markdown);
  return generateSlim(mergeConfig(parsed, usualFill(parsed)));
};

const outputRow = (output: string) =>
  output.split("\n").find((line) => line.startsWith("| **CI runner labels** |"));

describe("CI runner labels row (#460)", () => {
  // Failure prevented: regenerate drops or rewrites a decision the operator recorded.
  it.each([
    ["labels with a comma", "`self-hosted, windows`", "self-hosted, windows"],
    ["the public repository value", "`hosted (public repository)`", "hosted (public repository)"],
    ["a value without backticks", "self-hosted, windows", "self-hosted, windows"],
    [
      "a second label set for Linux jobs",
      "`self-hosted, windows`; Linux jobs: `self-hosted, linux`",
      "`self-hosted, windows`; Linux jobs: `self-hosted, linux`",
    ],
    [
      "two label sets without backticks",
      "self-hosted, windows; Linux jobs: self-hosted, linux",
      "self-hosted, windows; Linux jobs: self-hosted, linux",
    ],
  ])("keeps %s through two regenerates", (_name, cell, value) => {
    const output = regenerate(repoConfig(labelsRow(cell)));
    expect(parseConfig(output).ciRunnerLabels).toBe(value);
    expect(regenerate(output)).toBe(output);
  });

  // Failure prevented: the page guesses a label, or the row is missing from the file.
  it.each([
    ["no row", repoConfig()],
    ["an empty cell", repoConfig(labelsRow(""))],
  ])("writes an empty row for %s", (_name, markdown) => {
    const output = regenerate(markdown);
    expect(outputRow(output)).toMatch(/^\| \*\*CI runner labels\*\* \| {2}\| optional; /);
    expect(parseConfig(output).ciRunnerLabels).toBe("");
    expect(parseConfig(output).defaultBranch).toBe("master");
    expect(regenerate(output)).toBe(output);
  });

  // Failure prevented: the operator cannot enter or clear the value in the page.
  it("has an optional field whose entry and clearing reach the output", () => {
    const html = renderToStaticMarkup(<GithubProjectsTool canonMarkdown={null} />);
    expect(html).toContain('aria-label="CI runner labels"');
    expect(html).toContain("CI runner labels are optional.");

    const parsed = parseConfig(repoConfig(labelsRow("`self-hosted, windows`")));
    const entered = mergeConfig(parsed, overridesToPartial({ ciRunnerLabels: "hosted (public repository)" }));
    expect(outputRow(generateSlim(entered))).toContain("| `hosted (public repository)` |");

    const cleared = mergeConfig(parsed, overridesToPartial({ ciRunnerLabels: "" }));
    expect(configChecklist(cleared).find((i) => i.key === "ciRunnerLabels")?.status).toBe("missing");
    expect(outputRow(generateSlim(cleared))).toMatch(/\| {2}\|/);
  });
});
