// Runbook page checks (#430, tests R4, R5 and R7). Source and render checks; no browser.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { afterEach, describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { LabView } from "./lab-view";
import { loadLabRunbook } from "./load-runbook";

const canonical = path.resolve(process.cwd(), "../../docs/lab/RUNBOOK.md");
const bundled = path.join(process.cwd(), "content", "lab", "RUNBOOK.md");
const escapeHtml = (text: string) =>
  text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;").replaceAll("'", "&#39;");

const tmpDirs: string[] = [];
afterEach(() => {
  for (const dir of tmpDirs.splice(0)) fs.rmSync(dir, { recursive: true, force: true });
});

describe("lab runbook page", () => {
  it("R4 the bundled copy equals docs/lab/RUNBOOK.md", () => {
    expect(fs.existsSync(bundled)).toBe(true);
    expect(fs.readFileSync(bundled, "utf8")).toBe(fs.readFileSync(canonical, "utf8"));
    expect(loadLabRunbook()).toBe(fs.readFileSync(canonical, "utf8"));
  });

  it("R4 the loader prefers the bundled copy and returns null without one", () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), "lab-runbook-"));
    tmpDirs.push(dir);
    expect(loadLabRunbook(dir)).toBeNull();
    fs.mkdirSync(path.join(dir, "content", "lab"), { recursive: true });
    fs.writeFileSync(path.join(dir, "content", "lab", "RUNBOOK.md"), "# bundled\n", "utf8");
    expect(loadLabRunbook(dir)).toBe("# bundled\n");
  });

  it("R5 the /lab page renders each runbook heading", () => {
    const html = renderToStaticMarkup(<LabView />);
    const headings = [...fs.readFileSync(canonical, "utf8").matchAll(/^(#{1,3}) (.+)$/gm)];
    expect(headings.length).toBeGreaterThanOrEqual(9);
    for (const [, hashes, text] of headings) {
      expect(html).toContain(`<h${hashes.length}>${escapeHtml(text)}</h${hashes.length}>`);
    }
    expect(html).toContain("Quick manual test (operator only)");
    expect(html.indexOf("Quick manual test (operator only)")).toBeLessThan(html.indexOf("Test an installer and roll back"));
  });

  it("R7 the rendered page has no relative link: each href is a full URL or a site path", () => {
    const html = renderToStaticMarkup(<LabView />);
    const hrefs = [...html.matchAll(/href="([^"]*)"/g)].map((m) => m[1]);
    expect(hrefs.length).toBeGreaterThan(0);
    expect(html).not.toMatch(/href="\.{1,2}\//);
    for (const href of hrefs) {
      expect(href, href).toMatch(/^(https:\/\/|\/(?!\/))/);
    }
  });
});
