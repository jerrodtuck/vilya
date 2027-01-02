// #285: Cursor daytime Task/BoN primary; Worker A three-step is fallback.
// Anchors from #219 / #247 / #253 remain for the collapsed fallback path.
import { describe, expect, it } from "vitest";
import {
  CURSOR_ORCH_PROMPT_ID,
  CURSOR_ORCH_PROMPT_LABEL,
  CURSOR_WORKER_A_PROMPT_ID,
  CURSOR_WORKER_A_PROMPT_LABEL,
} from "./cursor-dispatch";
import { PROMPTS } from "./prompts";

function orchGroup() {
  const orch = PROMPTS.find((g) => g.node === "ORCH");
  expect(orch).toBeDefined();
  return orch!;
}

describe("Cursor Task/BoN dispatch (#285)", () => {
  it("anchors orchestrator + Worker A paste cards for the path panel", () => {
    const orch = orchGroup();
    const orchKickoff = orch.items.find((i) => i.label === CURSOR_ORCH_PROMPT_LABEL);
    const workerA = orch.items.find((i) => i.label === CURSOR_WORKER_A_PROMPT_LABEL);
    expect(orchKickoff?.id).toBe(CURSOR_ORCH_PROMPT_ID);
    expect(workerA?.id).toBe(CURSOR_WORKER_A_PROMPT_ID);
  });
});
