// The /orch grant panel teaches /vl-grant with the words of the skill (#465).
import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { parseFrontmatter } from "@/shared/skills/frontmatter";
import { copiedLimits, fixedGateItems } from "@/shared/testing/grant-limits";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { OperatorGrantPanel } from "./orchestrator-view";

const skill = fs.readFileSync(
  path.resolve(process.cwd(), "../../skills/vl-grant/SKILL.md"),
  "utf8"
);
const description = String(parseFrontmatter(skill).data.description);
const html = renderToStaticMarkup(<OperatorGrantPanel />);

const matches = (text: string, pattern: RegExp) => [...text.matchAll(pattern)].map((m) => m[1]);

describe("/orch timed operator grant panel (#465)", () => {
  // Failure prevented: the page and the skill differ after a later edit.
  it("names each command of the skill description, and no other command", () => {
    const skillCommands = matches(description, /^(\/vl-grant[^(\n]*?) \(/gm);
    expect(skillCommands).toHaveLength(6);
    expect(matches(html, /<td><code>([^<]+)<\/code><\/td>/g)).toEqual(skillCommands);
  });

  it("names each part of the skill description, and no other part", () => {
    const parts = /^PARTS: (.+)\.$/m.exec(description)?.[1].split(", ") ?? [];
    expect(parts).toHaveLength(5);
    const list = html.split("<code>PARTS</code>:")[1]?.split("On Claude Code")[0] ?? "";
    expect(matches(list, /<code>([^<]+)<\/code>/g)).toEqual(parts);
  });

  // Failure prevented: a text with no source.
  it("links the grant rule and the skill page", () => {
    expect(html).toContain(`href="${OPERATOR_GRANT_URL}"`);
    expect(html).toContain('href="/skills/vl-grant"');
  });

  // Failure prevented: the operator gives the merge part and expects to look at each PR first (#475).
  it("says that the merge part covers each merge routing", () => {
    const text = html.replace(/\s+/g, " ");
    expect(text).toContain("The merge part covers a PR of each merge routing");
    expect(text).toContain("before you look at it or before its live check");
  });

  // Failure prevented: the operator does not expect a deploy with no person present (#462).
  it("says that a covered merge can deploy and names the value that stops it", () => {
    const text = html.replace(/<[^>]*>/g, "").replace(/\s+/g, " ");
    expect(text).toContain("a covered merge starts a production deploy with no person present");
    expect(text).toContain("With yes — never under a grant, each merge waits for you");
    expect(text).not.toContain("A merge waits for you where the row");
  });

  // Failure prevented: a second copy of a limit list on the page.
  it("repeats no fixed-gate item and no merge class", () => {
    expect(fixedGateItems()).toHaveLength(5);
    expect(copiedLimits(html)).toEqual([]);
  });
});
