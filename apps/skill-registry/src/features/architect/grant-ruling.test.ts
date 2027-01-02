// /architect says who rules at a fork during a timed grant (#465).
import { describe, expect, it } from "vitest";
import { copiedLimits } from "@/shared/testing/grant-limits";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { DEFAULT_DRAWER, GRANT_RULING, NODES } from "./data";

describe("/architect ruling during a grant (#465)", () => {
  // Failure prevented: one of the two places still says only that the operator decides.
  it("is in the fork node and in the default drawer", () => {
    for (const body of [NODES.FORK.bodyHtml, DEFAULT_DRAWER.bodyHtml]) {
      expect(body).toContain(GRANT_RULING);
      expect(body.toLowerCase()).toContain("the operator decides");
    }
  });

  // Failure prevented: the page says that the Architect can open a gate.
  it("names the decision part, says a ruling clears no fixed gate and links the rule", () => {
    expect(GRANT_RULING).toContain("with the decision part, the Architect rules and records");
    expect(GRANT_RULING).toContain("A ruling clears no fixed gate");
    expect(GRANT_RULING).toContain(`href="${OPERATOR_GRANT_URL}"`);
    expect(copiedLimits(GRANT_RULING)).toEqual([]);
  });
});
