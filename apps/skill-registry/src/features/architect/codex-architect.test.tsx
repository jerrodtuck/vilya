import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { CodexArchitect } from "./codex-architect";

describe("Codex architect entry", () => {
  it("links to orchestration for the Codex host", () => {
    const html = renderToStaticMarkup(<CodexArchitect />);
    expect(html).toContain('href="/orch?host=codex"');
  });
});
