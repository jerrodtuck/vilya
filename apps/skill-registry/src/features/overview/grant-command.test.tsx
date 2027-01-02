// The overview links the grant rule (#465).
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { OverviewView } from "./overview-view";

describe("overview grant link (#465)", () => {
  it("links the grant rule", () => {
    expect(renderToStaticMarkup(<OverviewView />)).toContain(`href="${OPERATOR_GRANT_URL}"`);
  });
});
