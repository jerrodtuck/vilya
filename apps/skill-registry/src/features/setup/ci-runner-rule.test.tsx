// /setup links the CI runner rule next to the labels row (#465).
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { GithubProjectsTool } from "./github-projects-tool";

describe("/setup CI runner section (#465)", () => {
  it("links the rule file", () => {
    const html = renderToStaticMarkup(<GithubProjectsTool canonMarkdown={null} />);
    expect(html).toContain('href="https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/ci-runners.md"');
  });
});
