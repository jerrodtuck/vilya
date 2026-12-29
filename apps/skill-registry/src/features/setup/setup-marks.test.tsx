// #473: the page showed Markdown marks as text.
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { PlanExecuteSection } from "./plan-execute-section";

describe("setup plan-execute text has no visible Markdown marks (#473)", () => {
  it("shows the marks as markup", () => {
    const html = renderToStaticMarkup(<PlanExecuteSection />);
    const text = html.replace(/<[^>]+>/g, "");
    expect(text).not.toContain("`");
    expect(text).not.toContain("**");
    expect(html).toContain("<code>.worktreeinclude</code> is the shared");
  });
});
