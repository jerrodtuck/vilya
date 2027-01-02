// Site nav check (#430, test R6): the lab runbook page is reachable from the nav.
import { describe, expect, it, vi } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";

vi.mock("next/navigation", () => ({ usePathname: () => "/lab" }));

describe("site nav", () => {
  it("R6 links to /lab with the label Lab, and marks it active on /lab", async () => {
    const { SiteNav } = await import("./site-nav");
    const html = renderToStaticMarkup(<SiteNav />);
    expect(html).toContain('<a class="on" href="/lab">Lab</a>');
  });
});
