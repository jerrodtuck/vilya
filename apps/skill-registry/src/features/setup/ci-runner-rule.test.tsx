// /setup teaches the CI runner rule next to the labels row (#465).
import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { copiedLimits } from "@/shared/testing/grant-limits";
import { GithubProjectsTool } from "./github-projects-tool";

const rule = fs.readFileSync(
  path.resolve(process.cwd(), "../../skills/vl-handoff/references/ci-runners.md"),
  "utf8"
);

describe("/setup CI runner section (#465)", () => {
  const html = renderToStaticMarkup(<GithubProjectsTool canonMarkdown={null} />);
  const section = /id="ci-runners"[\s\S]*?<\/p>/.exec(html)?.[0] ?? "";
  const text = section.replaceAll("&#x27;", "'");

  // Failure prevented: the rule has no teaching text, or the text differs from the rule.
  it.each([
    "A job in a private repository runs on a self-hosted runner of the operator by default.",
    "A GitHub-hosted runner needs the operator's yes for that workflow.",
    "A public repository keeps hosted runners.",
  ])("states the sentence of the rule: %s", (statement) => {
    expect(rule).toContain(statement);
    expect(text).toContain(statement);
  });

  it("links the rule file and repeats no limit", () => {
    expect(section).toContain(
      'href="https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/ci-runners.md"'
    );
    expect(copiedLimits(section)).toEqual([]);
  });
});
