// /architect says who rules at a fork during a timed grant (#465).
import { describe, expect, it } from "vitest";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { DEFAULT_DRAWER, NODES } from "./data";

describe("/architect ruling during a grant (#465)", () => {
  it("links the grant rule from the fork node and from the default drawer", () => {
    for (const body of [NODES.FORK.bodyHtml, DEFAULT_DRAWER.bodyHtml]) {
      expect(body).toContain(`href="${OPERATOR_GRANT_URL}"`);
    }
  });
});
