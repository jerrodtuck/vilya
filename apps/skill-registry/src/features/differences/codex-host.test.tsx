import { describe, expect, it, vi } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
const current = vi.hoisted(() => ({ host: "codex" }));
vi.mock("next/navigation", () => ({ usePathname: () => "/differences", useRouter: () => ({ replace: vi.fn() }), useSearchParams: () => new URLSearchParams("host=" + current.host) }));
import { HostPanel } from "./host-panel";
import { HOST_FLOWS, HOST_LABEL, SHARED_BOARD } from "./host-story";

describe("Codex differences host view", () => {
  it("has a complete flow against the same board contract", () => {
    expect(Object.keys(HOST_LABEL).sort()).toEqual(["cc", "codex", "cursor"]);
    for (const host of ["cc", "cursor", "codex"] as const) expect(HOST_FLOWS[host].steps.map(s => s.board).sort()).toEqual(SHARED_BOARD.map(s => s.id).sort());
  });
  it("links the Codex view to the Codex setup and orchestration pages", () => {
    current.host = "codex";
    const html = renderToStaticMarkup(<HostPanel />);
    for (const href of ["/setup?host=codex", "/orch?host=codex"]) expect(html).toContain(`href="${href}"`);
  });
  it("keeps only the host tabs in the sticky bar (#469)", () => {
    const html = renderToStaticMarkup(<HostPanel />);
    const bar = /<div class="diff-host-bar"[^>]*>(<div class="toggle"[\s\S]*?<\/div>)<\/div>/.exec(html);
    expect(bar?.[1]).toContain("<button");
    expect(html.slice(bar!.index + bar![0].length)).toMatch(/^<p class="muted diff-host-objective">/);
  });
  it.each(["cc", "cursor"])("preserves the %s matrix/path", host => {
    current.host = host;
    const html = renderToStaticMarkup(<HostPanel />);
    expect(html).toContain(HOST_LABEL[host as "cc" | "cursor"] + " happy path");
    expect(html).not.toContain("Codex evidence and limits");
    expect(html).not.toContain("Automatic cleanup and deliberate close-out");
  });
});
