// Site nav check (#438): the local files page is reachable from the nav.
import { describe, expect, it, vi } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";

vi.mock("next/navigation", () => ({ usePathname: () => "/local-files" }));

describe("site nav", () => {
  it("links to /local-files with the label Local files, and marks it active there", async () => {
    const { SiteNav } = await import("../site-nav");
    const html = renderToStaticMarkup(<SiteNav />);
    expect(html).toContain('<a class="on" href="/local-files">Local files</a>');
  });
});
