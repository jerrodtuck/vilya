// The overview grant sentence names the command and links the rule (#465).
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { copiedLimits } from "@/shared/testing/grant-limits";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { OverviewView } from "./overview-view";

describe("overview grant sentence (#465)", () => {
  const html = renderToStaticMarkup(<OverviewView />);
  const sentence = /For unattended work[\s\S]*?shows its options\./.exec(html)?.[0] ?? "";

  // Failure prevented: the operator does not learn the command, or the text has no source.
  it("names /vl-grant, links the rule and repeats no limit", () => {
    expect(sentence).toContain("<code>/vl-grant</code>");
    expect(sentence).toContain(`href="${OPERATOR_GRANT_URL}"`);
    expect(copiedLimits(sentence)).toEqual([]);
  });
});
