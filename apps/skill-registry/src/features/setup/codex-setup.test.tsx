import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { CodexSetup } from "./codex-setup";

describe("Codex setup", () => {
  it("links the Codex pages of the other seats", () => {
    const html = renderToStaticMarkup(<CodexSetup />);
    for (const href of ["/orch?host=codex", "/architect?host=codex", "/differences?host=codex"]) expect(html).toContain(`href="${href}"`);
  });
});
