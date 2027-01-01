import { describe, expect, it } from "vitest";
import { categorize, invocationOf, levelOf, stackOf } from "./meta";
import { loadSkill } from "./load-skills";
import type { Skill } from "./types";

const skill = (frontmatter: Skill["frontmatter"]): Skill => ({
  slug: "x",
  frontmatter,
  body: "",
  filePath: "skills/x/SKILL.md",
});

describe("levelOf", () => {
  it("defaults to user when frontmatter is silent", () => {
    expect(levelOf(skill({}))).toBe("user");
  });

  it("honors an explicit project level", () => {
    expect(levelOf(skill({ level: "project" }))).toBe("project");
  });

  it("treats junk values as user", () => {
    expect(levelOf(skill({ level: "global" as never }))).toBe("user");
  });
});

describe("categorize", () => {
  it("buckets vl-* slugs into review / autonomous / recall / process", () => {
    expect(categorize("vl-crucible-python")).toBe("review");
    expect(categorize("vl-crucible-nextjs")).toBe("review");
    expect(categorize("vl-plan")).toBe("autonomous");
    expect(categorize("vl-history")).toBe("recall");
    expect(categorize("vl-product-map")).toBe("recall");
    expect(categorize("vl-start-feature")).toBe("process");
    expect(categorize("vl-arch")).toBe("process");
    expect(categorize("vl-orch-claude")).toBe("process");
    expect(categorize("vl-orch-cursor")).toBe("process");
    expect(categorize("vl-ask")).toBe("process");
  });
});

describe("vl-grant listing (#462)", () => {
  // Failure prevented: the site lists the grant skill as one that a model can start.
  it("is a process skill that only the operator starts", () => {
    expect(categorize("vl-grant")).toBe("process");
    expect(
      invocationOf({ ...skill({ "disable-model-invocation": true }), slug: "vl-grant" })
    ).toBe("manual only");
  });
});

describe("vl-wdunfm listing (#476)", () => {
  // Failure prevented: the site lists the skill as one that a model can start.
  it("is a process skill that only the operator starts", () => {
    const listed = loadSkill("vl-wdunfm");
    expect(listed).not.toBeNull();
    expect(categorize("vl-wdunfm")).toBe("process");
    expect(invocationOf(listed!)).toBe("manual only");
  });
});

describe("stackOf", () => {
  it("names every crucible dialect's stack", () => {
    expect(stackOf("vl-crucible-blazor")).toBe("Blazor / .NET");
    expect(stackOf("vl-crucible-nextjs")).toBe("Next.js / React");
    expect(stackOf("vl-crucible-fastapi")).toBe("FastAPI / Python");
    expect(stackOf("vl-crucible-django")).toBe("Django / Python");
    expect(stackOf("vl-crucible-python")).toBe("General Python");
    expect(stackOf("vl-crucible-ml")).toBe("Python ML / Data");
    expect(stackOf("vl-crucible-go")).toBe("Go");
  });

  it("falls back to any stack for process skills", () => {
    expect(stackOf("vl-start-feature")).toBe("any stack");
  });
});
