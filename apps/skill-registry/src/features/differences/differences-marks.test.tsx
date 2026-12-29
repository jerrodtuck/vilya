// #471: the page showed Markdown marks as text.
import { describe, expect, it, vi } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
const current = vi.hoisted(() => ({ host: "cc" }));
vi.mock("next/navigation", () => ({ usePathname: () => "/differences", useRouter: () => ({ replace: vi.fn() }), useSearchParams: () => new URLSearchParams("host=" + current.host) }));
import { DifferencesView } from "./differences-view";

describe("differences text has no visible Markdown marks (#471)", () => {
  it.each(["cc", "cursor", "codex"])("%s tab", host => {
    current.host = host;
    const html = renderToStaticMarkup(<DifferencesView />);
    const text = html.replace(/<[^>]+>/g, "");
    expect(text).not.toContain("`");
    expect(text).not.toContain("**");
    if (host !== "codex") expect(html).toContain("<code>.worktreeinclude</code>");
  });
});
