import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { getSkillRaw, loadSkill } from "./load-skills";

const canonicalPath = path.resolve(process.cwd(), "../../skills/vl-crucible-nextjs/SKILL.md");

describe("registry delivery of a skill", () => {
  it("returns the canonical skill byte-identical and parses its metadata", () => {
    const canonical = fs.readFileSync(canonicalPath, "utf8");
    expect(getSkillRaw("vl-crucible-nextjs")).toBe(canonical);
    const skill = loadSkill("vl-crucible-nextjs");
    expect(skill?.frontmatter["codex-invocation"]).toBe("$vl-crucible-nextjs");
  });
});
