// Feature slice: lab — the lab runbook page (server component, #430).
// It renders the bundled docs/lab/RUNBOOK.md, so the page and the file have one text.
import { marked } from "marked";
import { loadLabRunbook } from "./load-runbook";

function renderRunbook(markdown: string): string {
  return marked.parse(markdown, { async: false }) as string;
}

export function LabView() {
  const markdown = loadLabRunbook();
  // The prebuild sync bundles the runbook. Without it, fail the build instead of shipping an empty page.
  if (markdown === null) {
    throw new Error("Lab runbook missing: run npm run sync:lab-runbook (docs/lab/RUNBOOK.md).");
  }
  return (
    <>
      <div className="eyebrow">Shared Windows lab</div>
      <article className="md" dangerouslySetInnerHTML={{ __html: renderRunbook(markdown) }} />
    </>
  );
}
