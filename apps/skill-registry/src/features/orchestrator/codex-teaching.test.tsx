import fs from "node:fs";
import { loadAllSkills } from "../../shared/skills/load-skills";
import { getCodexSkillSupport } from "../../shared/skills/meta";
import { codexSkillInvoke } from "../../shared/skills/skill-affordance";
import { SKILL_SLUGS } from "../../shared/skills/invokes";
import { describe, expect, it, vi } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { CODEX_PROMPTS } from "./codex-prompts";
import { CodexOrchestration } from "./codex-orchestration";
import { filterPromptsForHost } from "./orch-host";
import { PROMPTS } from "./prompts";

vi.mock("next/navigation", () => ({ usePathname: () => "/orch", useRouter: () => ({ replace: vi.fn() }), useSearchParams: () => new URLSearchParams("host=codex") }));
import { OrchHostPanel } from "./orch-host-panel";

describe("Codex orchestration teaching", () => {
  const cards = CODEX_PROMPTS.flatMap(group => group.items);
  it("integrates every canonical skill without unclassified metadata", () => {
    const skills = loadAllSkills();
    const canonical = fs.readdirSync("../../skills", { withFileTypes: true }).filter(entry => entry.isDirectory() && fs.existsSync("../../skills/" + entry.name + "/SKILL.md")).map(entry => entry.name).sort();
    expect(skills.map(skill => skill.slug).sort()).toEqual(canonical);
    expect(canonical).toContain(SKILL_SLUGS.orchestratorCodex);
    for (const skill of skills) expect(getCodexSkillSupport(skill).support, skill.slug).not.toBe("unclassified");
  });
  it("offers only supported prompt skills and uses the integrated invocation contract", () => {
    const skills = loadAllSkills();
    for (const card of cards.filter(card => card.skill)) {
      const skill = skills.find(skill => skill.slug === card.skill)!;
      expect(skill, card.label).toBeDefined();
      const support = getCodexSkillSupport(skill);
      expect(support.canInvoke, card.label).toBe(true);
      expect(support.invocation).toBe(codexSkillInvoke(skill.slug));
    }
    expect(cards[0].skill).toBe(SKILL_SLUGS.orchestratorCodex);
  });
  it("renders only Codex workflow for a Codex URL, never borrowed dispatch panels", () => {
    const html = renderToStaticMarkup(<OrchHostPanel />);
    expect(html).toContain('id="codex-dispatch-path"');
    expect(html).not.toContain('id="claude-dispatch-path"');
    expect(html).not.toContain('id="cursor-dispatch-path"');
    expect(filterPromptsForHost(PROMPTS, "codex")).toEqual(CODEX_PROMPTS);
    for (const host of ["cc", "cursor"] as const) expect(filterPromptsForHost(PROMPTS, host).flatMap(g => g.items).some(item => item.host === "codex")).toBe(false);
  });
  it("keeps only the host tabs in the sticky bar (#469)", () => {
    const html = renderToStaticMarkup(<OrchHostPanel />);
    const bar = /<div class="diff-host-bar"[^>]*>(<div class="toggle"[\s\S]*?<\/div>)<\/div>/.exec(html);
    expect(bar?.[1]).toContain("<button");
    expect(html.slice(bar!.index + bar![0].length)).toMatch(/^<p class="muted diff-host-objective">/);
  });
  it("links installation, architect and differences pages for the Codex host", () => {
    const html = renderToStaticMarkup(<CodexOrchestration />);
    for (const href of ['/setup?host=codex', '/architect?host=codex', '/differences?host=codex']) expect(html).toContain(`href="${href}"`);
  });
});
