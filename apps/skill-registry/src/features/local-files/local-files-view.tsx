// Feature slice: local-files — the page for the local files rule (server component, #438).
// It renders the two rule files of the vl-handoff skill, so the page and the skills have one text.
import { getSkillReferenceRaw } from "@/shared/skills/load-skills";
import { PAGE_FILES, renderRuleHtml } from "./rule-html";

const SKILL = "vl-handoff";

function RuleFile({ fileName }: { fileName: string }) {
  const markdown = getSkillReferenceRaw(SKILL, fileName);
  // The prebuild sync bundles the skills. Without the file, fail the build instead of shipping an empty page.
  if (markdown === null) {
    throw new Error(`Local files rule missing: run npm run sync:skills (skills/${SKILL}/references/${fileName}).`);
  }
  return (
    <article
      className="md"
      id={PAGE_FILES[fileName]}
      dangerouslySetInnerHTML={{ __html: renderRuleHtml(markdown) }}
    />
  );
}

export function LocalFilesView() {
  return (
    <>
      <div className="eyebrow">Local files</div>
      <p className="lead">
        A session makes files that do not belong in git: test output, evidence,
        logs, lab files and installers. Each such file goes in{" "}
        <code>local/</code> of the main clone. This page shows the rule and the
        adoption procedure with the same text that the skills use.
      </p>
      <p className="muted">
        On this page: <a href="#the-subfolders">the layout</a> ·{" "}
        <a href="#what-this-rule-does-not-move">what the rule does not move</a> ·{" "}
        <a href="#the-two-lines-of-a-repository">the two lines of a repository</a> ·{" "}
        <a href="#adoption">adoption and the old-file list</a>
      </p>
      {Object.keys(PAGE_FILES).map((fileName) => (
        <RuleFile key={fileName} fileName={fileName} />
      ))}
    </>
  );
}
