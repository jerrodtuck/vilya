// #245, #494: both orchestrator standing orders teach that live checks are chips,
// that a lab run is not, and that nothing commits to master.
import { describe, expect, it } from "vitest";
import { CLAUDE_ORCH_PROMPT_LABEL } from "./claude-dispatch";
import { CURSOR_ORCH_PROMPT_LABEL } from "./cursor-dispatch";
import {
  LIVE_CHECKS_ASIDE,
  LIVE_CHECKS_DOCTRINE,
  PROMPTS,
} from "./prompts";

function orchItem(label: string) {
  const orch = PROMPTS.find((g) => g.node === "ORCH");
  expect(orch).toBeDefined();
  const item = orch!.items.find((i) => i.label === label);
  if (!item) throw new Error(`missing ORCH item: ${label}`);
  return item.text;
}

describe("Live checks are chips; a lab run is not (#245, #494)", () => {
  it("keeps other live checks as chips, with verify-the-claim and no master commits", () => {
    expect(LIVE_CHECKS_DOCTRINE).toContain(
      "Live verification other than a lab run (end-to-end smokes, probe runs) is dispatched as a chip",
    );
    expect(LIVE_CHECKS_DOCTRINE).toContain("isolation strategy");
    expect(LIVE_CHECKS_DOCTRINE).toContain("dispatch → monitor → verify-the-claim");
    expect(LIVE_CHECKS_DOCTRINE).toContain("single-command state checks");
    expect(LIVE_CHECKS_DOCTRINE).toMatch(/never commit to the default branch/i);
    expect(LIVE_CHECKS_DOCTRINE).toContain("DECISIONS.md");
  });

  it("sends a lab run to a session in the main clone, not to a chip", () => {
    expect(LIVE_CHECKS_DOCTRINE).toContain("A run on the shared lab VM is not a chip.");
    expect(LIVE_CHECKS_DOCTRINE).toContain(
      "A separate session in the main clone, which the operator opens, starts the run. The orchestrator does not start it.",
    );
    expect(LIVE_CHECKS_DOCTRINE).toContain(
      "The ask carries the paste text of the lab session rule (references/lab-session.md of the vl-lab skill), filled in.",
    );
    expect(LIVE_CHECKS_DOCTRINE).not.toContain("skills/vl-lab/references/lab-session.md");
    expect(LIVE_CHECKS_DOCTRINE).not.toMatch(/lab rollout steps|Lab runs are chips/i);
  });

  it("gives no consent to stop a process", () => {
    expect(LIVE_CHECKS_DOCTRINE).toContain(
      "A chip stops only a process that it started. A chip never stops, kills or restarts a shared host, and a brief can name no exception.",
    );
    expect(LIVE_CHECKS_DOCTRINE).not.toMatch(/may stop\/restart/);
  });

  it("Claude and Cursor standing orders both compose the doctrine", () => {
    expect(orchItem(CLAUDE_ORCH_PROMPT_LABEL)).toContain(LIVE_CHECKS_DOCTRINE);
    expect(orchItem(CURSOR_ORCH_PROMPT_LABEL)).toContain(LIVE_CHECKS_DOCTRINE);
  });

  it("aside does not send a lab run to a chip", () => {
    expect(LIVE_CHECKS_ASIDE).not.toMatch(/lab\/live/i);
    expect(LIVE_CHECKS_ASIDE).toMatch(/live probes and commits to master — those are chips/);
    expect(LIVE_CHECKS_ASIDE).toContain("A lab run is a separate session in the main clone.");
  });
});
