import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { ClaudeDispatchPath } from "../../features/orchestrator/claude-dispatch-path";
import { CursorDispatchPath } from "../../features/orchestrator/cursor-dispatch-path";
import { PlanExecuteSection } from "../../features/setup/plan-execute-section";

describe("links to the Differences page", () => {
  it.each([ClaudeDispatchPath, CursorDispatchPath, PlanExecuteSection])("has a link to /differences (%#)", Component => {
    const html = renderToStaticMarkup(<Component />);
    expect(html).toContain('href="/differences"');
  });
});
