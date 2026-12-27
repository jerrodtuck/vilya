// Feature slice: local-files — turn a rule file into page HTML (#438).
// The rule files link each other and sibling skills with relative paths. On the
// page those links go to a heading of this page, a skill page or the source on GitHub.
import { marked } from "marked";

const SOURCE_DIR = "skills/vl-handoff/references";
const REPO_BLOB = "https://github.com/jerrodtuck/vilya/blob/master";

/** Anchor of each rule file that this page renders, for a link without a heading. */
export const PAGE_FILES: Record<string, string> = {
  "local-files.md": "rule",
  "local-files-adoption.md": "adoption",
};

/** The heading id that GitHub gives the same heading text. */
export function headingId(html: string): string {
  return html
    .replace(/<[^>]+>/g, "")
    .replace(/&[a-z#0-9]+;/gi, "")
    .toLowerCase()
    .replace(/[^a-z0-9 -]/g, "")
    .trim()
    .replace(/ /g, "-");
}

function resolveFromSource(relative: string): string {
  const parts = SOURCE_DIR.split("/");
  for (const part of relative.split("/")) {
    if (part === "..") parts.pop();
    else if (part !== ".") parts.push(part);
  }
  return parts.join("/");
}

/** Where a relative link of a rule file goes on the site. */
export function siteHref(href: string): string {
  if (/^(https?:|mailto:|#|\/)/.test(href)) return href;
  const [file, anchor] = href.split("#");
  if (file in PAGE_FILES) return `#${anchor || PAGE_FILES[file]}`;
  const resolved = resolveFromSource(file);
  const skill = /^skills\/([A-Za-z0-9_-]+)\/SKILL\.md$/.exec(resolved);
  if (skill) return `/skills/${skill[1]}`;
  return `${REPO_BLOB}/${resolved}${anchor ? `#${anchor}` : ""}`;
}

export function renderRuleHtml(markdown: string): string {
  const html = marked.parse(markdown, { async: false }) as string;
  return html
    .replace(/<h([23])>(.*?)<\/h\1>/g, (_m, level: string, inner: string) =>
      `<h${level} id="${headingId(inner)}">${inner}</h${level}>`)
    .replace(/href="([^"]+)"/g, (_m, href: string) => `href="${siteHref(href)}"`);
}
