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
  "",
].join("\n");

const deployRow = (cell: string) => `| **Merge deploys to production** | ${cell} | optional |`;

const regenerate = (markdown: string) => {
  const parsed = parseConfig(markdown);
  return generateSlim(mergeConfig(parsed, usualFill(parsed)));
};

const outputRow = (output: string) =>
  output.split("\n").find((line) => line.startsWith("| **Merge deploys to production** |"));

describe("Merge deploys to production row (#462)", () => {
  // Failure prevented: the defect of #460 for this row - regenerate drops or rewrites it.
  it.each([
    ["no"],
    ["yes"],
    ["yes — allowed under a grant ([entry](docs/DECISIONS.md#2027-01-02--deploy))"],
  ])("keeps %s through two regenerates", (value) => {
    const output = regenerate(repoConfig(deployRow(value)));
    expect(parseConfig(output).mergeDeploysToProduction).toBe(value);
    expect(regenerate(output)).toBe(output);
  });

  // Failure prevented: the page writes `no`, and a grant then merges a deploying change.
  it.each([
    ["no row", repoConfig()],
    ["an empty cell", repoConfig(deployRow(""))],
  ])("writes an empty row for %s and says that blank is yes", (_name, markdown) => {
    const output = regenerate(markdown);
    expect(outputRow(output)).toMatch(/^\| \*\*Merge deploys to production\*\* \| {2}\| /);
    expect(outputRow(output)).toContain("blank or no row is treated as `yes`");
    expect(parseConfig(output).mergeDeploysToProduction).toBe("");
    expect(regenerate(output)).toBe(output);
  });

  // Failure prevented: the operator cannot enter or clear the value in the page.
  it("has a field whose entry and clearing reach the output", () => {
    const html = renderToStaticMarkup(<GithubProjectsTool canonMarkdown={null} />);
    expect(html).toContain('aria-label="Merge deploys to production"');
    expect(html).toContain("Blank is");

    const parsed = parseConfig(repoConfig(deployRow("`no`")));
    const entered = mergeConfig(parsed, overridesToPartial({ mergeDeploysToProduction: "yes" }));
    expect(outputRow(generateSlim(entered))).toContain("| yes |");

    const cleared = mergeConfig(parsed, overridesToPartial({ mergeDeploysToProduction: "" }));
    expect(configChecklist(cleared).find((i) => i.key === "mergeDeploysToProduction")?.status).toBe(
      "missing"
    );
    expect(outputRow(generateSlim(cleared))).toMatch(/\| {2}\|/);
  });
});
