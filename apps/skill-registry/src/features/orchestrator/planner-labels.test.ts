// #207: orchestrator copy must teach Planner labels, not retired auto:ready.
import { describe, expect, it } from "vitest";
import { FLOWS } from "./data";
import {
  PLANNER_ORCH_DOCTRINE,
  PROMPTS,
} from "./prompts";

function collectStrings(value: unknown): string {
  if (typeof value === "string") return value;
  if (Array.isArray(value)) return value.map(collectStrings).join("\n");
  if (value && typeof value === "object") {
    return Object.values(value).map(collectStrings).join("\n");
  }
  return "";
}

describe("Planner labels (#207)", () => {
  it("retires auto:ready from orchestrator prompts and flow copy", () => {
    const corpus = [
      collectStrings(PROMPTS),
      collectStrings(FLOWS),
      PLANNER_ORCH_DOCTRINE,
    ].join("\n");
    expect(corpus).not.toContain("auto:ready");
    expect(corpus).toContain("timed operator grant");
    expect(corpus).toContain("plan:ready");
    expect(corpus).toContain("needs:plan");
    expect(corpus).toContain("standing plan:ready poller");
  });

  it("standing plan:ready poller is orch-owned; intake is Planner-owned (#255/#261)", () => {
    expect(PLANNER_ORCH_DOCTRINE).toContain("orch owns plan:ready/active completion");
    expect(PLANNER_ORCH_DOCTRINE).toContain("Silent unchanged watcher checks");
    expect(PLANNER_ORCH_DOCTRINE).toContain("No process/completion self-watches for Planner");
    expect(PLANNER_ORCH_DOCTRINE).toContain("Planner owns needs:plan intake");
    expect(PLANNER_ORCH_DOCTRINE).toContain("Active-worker/expected-handoff watches use 120 seconds");
  });

  it("keeps Claude and Cursor standing orders on the shared Planner doctrine", () => {
    const orchGroup = PROMPTS.find((g) => g.node === "ORCH");
    expect(orchGroup).toBeDefined();
    const withDoctrine = orchGroup!.items.filter((i) =>
      i.text.includes(PLANNER_ORCH_DOCTRINE)
    );
    expect(withDoctrine.length).toBeGreaterThanOrEqual(2);
  });
});
