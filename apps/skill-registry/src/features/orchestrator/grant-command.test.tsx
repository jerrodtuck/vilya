// The /orch grant panel links the rule and the skill page (#465).
import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { OperatorGrantPanel } from "./orchestrator-view";

describe("/orch timed operator grant panel (#465)", () => {
  it("links the grant rule and the skill page", () => {
    const html = renderToStaticMarkup(<OperatorGrantPanel />);
    expect(html).toContain(`href="${OPERATOR_GRANT_URL}"`);
    expect(html).toContain('href="/skills/vl-grant"');
  });
});
