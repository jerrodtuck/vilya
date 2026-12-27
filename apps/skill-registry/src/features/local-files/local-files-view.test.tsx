// Local files page checks (#438). Source and render checks; no browser.
import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { LocalFilesView } from "./local-files-view";
import { siteHref } from "./rule-html";

const source = (name: string) =>
  fs.readFileSync(path.resolve(process.cwd(), "../../skills/vl-handoff/references", name), "utf8");

describe("local files page (#438)", () => {
  const html = renderToStaticMarkup(<LocalFilesView />);

  it("shows the layout and each exemption of the rule file", () => {
    const rule = source("local-files.md");
    const folders = [...rule.matchAll(/^\| `(local\/[^`]+)` \|/gm)].map((m) => m[1]);
    expect(folders).toHaveLength(5);
    for (const folder of folders) expect(html).toContain(`<code>${folder.replace("<", "&lt;").replace(">", "&gt;")}</code>`);

    const exemptions = rule.split("## What this rule does not move")[1].split("\n## ")[0];
    const items = [...exemptions.matchAll(/^- ([^.,]+)/gm)].map((m) => m[1]);
    expect(items).toHaveLength(4);
    for (const item of items) expect(html).toContain(item);
  });

  it("shows the adoption procedure with its two gates", () => {
    expect(html).toContain('id="adoption"');
    expect(html).toContain("Nothing is moved or deleted without the operator&#39;s yes for that list.");
    expect(html).toContain("A file that a running program uses moves only in a planned stop.");
  });

  it("has no relative link, and each link to a heading has its heading", () => {
    const hrefs = [...html.matchAll(/href="([^"]*)"/g)].map((m) => m[1]);
    const ids = new Set([...html.matchAll(/ id="([^"]*)"/g)].map((m) => m[1]));
    expect(hrefs.length).toBeGreaterThan(8);
    for (const href of hrefs) {
      expect(href, href).toMatch(/^(https:\/\/|\/(?!\/)|#)/);
      if (href.startsWith("#")) expect(ids.has(href.slice(1)), href).toBe(true);
    }
  });

  it("sends a link of a rule file to this page, a skill page or the source", () => {
    expect(siteHref("local-files.md#the-subfolders")).toBe("#the-subfolders");
    expect(siteHref("local-files-adoption.md")).toBe("#adoption");
    expect(siteHref("../../vl-lab/SKILL.md")).toBe("/skills/vl-lab");
    expect(siteHref("seat-naming.md#x")).toBe(
      "https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/seat-naming.md#x"
    );
    expect(siteHref("https://example.com/a.md")).toBe("https://example.com/a.md");
  });
});
