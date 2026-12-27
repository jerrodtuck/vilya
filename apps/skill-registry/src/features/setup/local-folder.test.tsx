import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { mergeConfig } from "./github-projects-config";
import { usualFill } from "./github-projects-defaults";
import { generateSlim } from "./github-projects-generate";
import { parseConfig } from "./github-projects-parse";
import { GithubProjectsTool } from "./github-projects-tool";
import { localFolderLines, LOCAL_FILES_RULE_URL } from "./local-folder";

const repoConfig = (...rows: string[]) => [
  "## Repo config",
  "| Key | Value | How to get it |",
  "|-----|-------|---------------|",
  "| **Stack** | `nextjs` | the repo's framework |",
  ...rows,
  "| Default branch | `master` | `git remote show origin` |",
  "",
].join("\n");

const regenerate = (markdown: string) => {
  const parsed = parseConfig(markdown);
  return generateSlim(mergeConfig(parsed, usualFill(parsed)));
};

describe("local folder config and lines (#435)", () => {
  it("a config without the row parses to local/ and Setup shows both default lines", () => {
    const parsed = parseConfig(repoConfig());
    expect(parsed.localFolder).toBe("");
    expect(parsed.defaultBranch).toBe("master");
    expect(localFolderLines(parsed.localFolder)).toEqual({
      gitignoreLine: "/local/",
      pointerLine: `Local files that do not belong in git go in local/ of the main clone, never in a worktree. Rule: ${LOCAL_FILES_RULE_URL}`,
    });
    // Regeneration keeps the cell empty: it must not write a name the repository did not set.
    expect(regenerate(repoConfig())).toMatch(/^\| \*\*Local folder\*\* \| {2}\|/m);

    const html = renderToStaticMarkup(<GithubProjectsTool canonMarkdown={null} />);
    expect(html).toContain('aria-label="Local folder"');
    expect(html).toContain(">/local/</pre>");
    expect(html).toContain("go in local/ of the main clone");
  });

  it("a config with another name generates both lines with that name", () => {
    const markdown = repoConfig("| **Local folder** | `work/` | optional |");
    const output = regenerate(markdown);
    expect(parseConfig(output).localFolder).toBe("work/");
    expect(regenerate(output)).toBe(output);

    const lines = localFolderLines(parseConfig(output).localFolder);
    expect(lines.gitignoreLine).toBe("/work/");
    expect(lines.pointerLine).toBe(
      `Local files that do not belong in git go in work/ of the main clone, never in a worktree. Rule: ${LOCAL_FILES_RULE_URL}`
    );
    expect(lines.pointerLine).not.toContain("local/ of");
  });
});
