import { describe, expect, it, vi } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
vi.mock("next/navigation", () => ({ usePathname: () => "/", useRouter: () => ({ replace: vi.fn() }), useSearchParams: () => new URLSearchParams() }));
import { OverviewView } from "./overview-view";

describe("overview communication guide", () => {
  it("links both skill pages and computes the default capacity scenario", () => {
    const html = renderToStaticMarkup(<OverviewView />);
    for (const href of ["/skills/vl-adhd", "/skills/vl-present"]) expect(html).toContain(`href="${href}"`);
    expect(html).toContain('id="communication-workers"');
    expect(html).toContain('<option value="2" selected="">2</option>');
    expect(html).toContain("Capacity: 400 jobs/hour. Load ratio: 100 percent. Backlog growth: 0 jobs/hour.");
  });
});
