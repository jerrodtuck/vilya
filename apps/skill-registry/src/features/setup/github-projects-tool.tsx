// Feature slice: setup — paste → parse → regenerate GITHUB-PROJECTS.md (client leaf).
"use client";

import { useEffect, useRef, useState, type ChangeEvent } from "react";
import {
  configChecklist,
  emptyConfig,
  mergeConfig,
  type GithubProjectsConfig,
} from "./github-projects-config";
import {
  STACK_PRESETS,
  suggestionFor,
  usualFill,
} from "./github-projects-defaults";
import { CrucibleVariantWarning } from "./crucible-variant-warning";
import { generateSlim } from "./github-projects-generate";
import { LocalFolderLines } from "./local-folder-lines";
import { parseConfig } from "./github-projects-parse";

const CI_RUNNERS_RULE_URL =
  "https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/ci-runners.md";

/** Policy fields remain editable; clearing them explicitly records an unknown value. */
function isPolicyField(key: string): boolean {
  return ["componentBaseline", "customComponentPolicy", "mergeAuthorization",
    "mergeDeploysToProduction", "localFolder", "ciRunnerLabels", "migrationTool",
    "migrationCommand", "migrationStatus"].includes(key);
}

/** Checklist key → config override. Empty non-policy fields mean "no override". */
type FieldOverrides = Record<string, string>;

export function overridesToPartial(overrides: FieldOverrides): Partial<GithubProjectsConfig> {
  const base = emptyConfig();
  const status = { ...base.statusOptions };
  let areaLabels = base.areaLabels;
  const scalar: Partial<GithubProjectsConfig> = {};

  for (const [key, raw] of Object.entries(overrides)) {
    const value = raw.trim();
    if (value === "" && !isPolicyField(key)) continue;

    switch (key) {
      case "owner":
      case "repo":
      case "projectNumber":
      case "projectId":
      case "statusFieldId":
      case "stack":
      case "crucibleVariant":
      case "testCommand":
      case "manualSmoke":
      case "migrationTool":
      case "migrationCommand":
      case "migrationStatus":
      case "componentBaseline":
      case "customComponentPolicy":
      case "mergeAuthorization":
      case "mergeDeploysToProduction":
      case "localFolder":
      case "ciRunnerLabels":
      case "defaultBranch":
      case "typeFieldLine":
      case "priorityFieldLine":
        scalar[key] = value;
        break;
      case "status.todo":
        status.todo = value;
        break;
      case "status.inProgress":
        status.inProgress = value;
        break;
      case "status.blocked":
        status.blocked = value;
        break;
      case "status.verifying":
        status.verifying = value;
        break;
      case "status.done":
        status.done = value;
        break;
      case "areaLabels":
        areaLabels = value
          .split(/[·,]/)
          .map((s) => s.trim())
          .filter(Boolean)
          .map((s) => (s.startsWith("area:") ? s : `area:${s}`));
        break;
      default:
        break;
    }
  }

  return {
    ...scalar,
    statusOptions: status,
    areaLabels,
  };
}

function CopyGenerated({ text }: { text: string }) {
  const [copied, setCopied] = useState(false);
  const timer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);

  useEffect(() => () => clearTimeout(timer.current), []);

  const copy = () => {
    if (!text || !navigator.clipboard?.writeText) return;
    // eslint-disable-next-line @typescript-eslint/no-floating-promises -- #381 baseline: existing clipboard action has no rejection handler; preserve behavior in #381
    navigator.clipboard.writeText(text).then(() => {
      setCopied(true);
      clearTimeout(timer.current);
      timer.current = setTimeout(() => setCopied(false), 1400);
    });
  };

  return (
    <button
      type="button"
      className={`copybtn${copied ? " done" : ""}`}
      onClick={copy}
      disabled={!text}
      style={{ position: "static" }}
    >
      {copied ? "Copied" : "Copy"}
    </button>
  );
}

function downloadMarkdown(text: string, filename: string) {
  const blob = new Blob([text], { type: "text/markdown;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
}

export function GithubProjectsTool({
  canonMarkdown,
}: {
  canonMarkdown: string | null;
}) {
  const [paste, setPaste] = useState("");
  const [overrides, setOverrides] = useState<FieldOverrides>({});

  const parsed = parseConfig(paste);
  const withOverrides = mergeConfig(parsed, overridesToPartial(overrides));
  const merged = mergeConfig(withOverrides, usualFill(withOverrides));
  const generated = generateSlim(merged);
  const checklist = configChecklist(merged);
  const kept = checklist.filter((i) => i.status === "kept").length;
  const missing = checklist.filter((i) => i.status === "missing").length;
  const pasteActive = paste.trim() !== "";
  const liveHint = pasteActive
    ? missing > 0
      ? `Live — ${kept} kept · ${missing} missing. Empty rows accept a value or a suggestion.`
      : `Live — ${kept} kept · 0 missing. Copy or download below.`
    : "Paste a file and/or fill missing checklist rows — usual Status ids and stack→crucible apply automatically.";

  const setOverrideValue = (key: string, value: string) => {
    setOverrides((prev) => {
      if (value === "" && !isPolicyField(key)) {
        const next = { ...prev };
        delete next[key];
        return next;
      }
      return { ...prev, [key]: value };
    });
  };

  const setOverride =
    (key: string) => (e: ChangeEvent<HTMLInputElement>) => {
      setOverrideValue(key, e.target.value);
    };

  return (
    <div className="gptool">
      <p className="muted" style={{ lineHeight: 1.55, marginTop: 0 }}>
        Paste a product repo&apos;s current file — an old full copy or an
        already-slim one — or leave blank for a new repo. The output is always
        the <b>config-only</b> format: your Repo config plus a pointer to the
        process canon, no process prose to go stale. Missing checklist rows get
        a text box; Status option ids and crucible (from stack) use the usual
        shared board defaults. Generated updates live — nothing is pushed to
        GitHub.
      </p>

      <p className="muted">
        Component baseline and custom component policy are repo decisions, never
        stack defaults. Name the library, location and constraints, or explicitly
        enter <code>none</code>. Name the custom-component rule and its authoritative
        approval record, or <code>n/a</code> with a reason. Blank means unknown.
        Keep approved component lists in the product repo or owning issue/PR.
      </p>

      <p className="muted">
        Merge authorization is an operator decision, never a default. Blank or{" "}
        <code>none</code>{" "}
        means every merge waits for the operator. A value names the PR class
        and links the operator-decided dated entry in this repo&apos;s{" "}
        <code>docs/DECISIONS.md</code>. Setup keeps a recorded row exactly and never
        writes one. See <code>/vl-merge-pr</code> Standing merge authorization.
      </p>

      <p className="muted">
        Merge deploys to production is a merge limit of a timed grant. Blank is
        treated as <code>yes</code>: a grant can then merge a{" "}
        <code>tests-only</code> PR, which starts a production deploy, and each
        other merge waits for the operator. A schema change or data migration
        always waits. Enter <code>no</code> only if a merge does not deploy this
        product. Only the operator enters{" "}
        <code>yes — never under a grant</code>, which makes each merge wait. Setup
        keeps a recorded row exactly and never writes one.
      </p>

      <p className="muted">
        Local folder is optional. Blank means <code>local/</code>, the folder of
        the main clone for local files that do not belong in git. Enter a value
        only if this repository needs another name.
      </p>

      <p className="muted">
        CI runner labels are optional. They are the <code>runs-on</code> labels
        for a private repository, for example <code>self-hosted, windows</code>.
        A public repository writes <code>hosted (public repository)</code>.
        Blank means not recorded. Setup never guesses a label.
      </p>

      <h3 className="gph3" id="ci-runners" style={{ scrollMarginTop: "6rem" }}>
        Where CI jobs run
      </h3>
      <p className="muted">
        A job in a private repository runs on a self-hosted runner of the
        operator by default. A GitHub-hosted runner needs the operator&apos;s yes
        for that workflow. A public repository keeps hosted runners. Read the{" "}
        <a href={CI_RUNNERS_RULE_URL} target="_blank" rel="noreferrer">
          CI runner rule
        </a>
        .
      </p>

      <p className="muted">
        Migration fields are optional repo settings, never stack defaults. Blank
        means unknown. Record the actual tool and verified application command;
        if the runner is missing, mark it pending and link its follow-up issue in
        Migration status. See the <a href="https://github.com/jerrodtuck/vilya/blob/master/docs/project-tracking/GITHUB-PROJECTS.md#database-migrations">database migration policy</a>
        {" "}in the process canon.
      </p>

      <label className="gplabel" htmlFor="gp-paste">
        Paste current <code>GITHUB-PROJECTS.md</code>
      </label>
      <textarea
        id="gp-paste"
        className="gptextarea"
        rows={10}
        value={paste}
        onChange={(e) => setPaste(e.target.value)}
        placeholder="Paste markdown here — or leave empty and fill missing checklist rows for a new repo"
        spellCheck={false}
      />
      <p
        className={`gplive${pasteActive || kept > 0 ? " active" : ""}`}
        aria-live="polite"
      >
        {liveHint}
      </p>

      <div className="gprow">
        <button
          type="button"
          className="setupbtn"
          onClick={() => {
            setPaste("");
            setOverrides({});
          }}
        >
          Clear
        </button>
      </div>

      <h3 className="gph3">
        Config checklist{" "}
        <span className="muted">
          ({kept} kept · {missing} missing)
        </span>
      </h3>
      <ul className="gpcheck">
        {checklist.map((item) => {
          const draft = overrides[item.key];
          const suggestion = suggestionFor(item.key, merged);
          const policyField = isPolicyField(item.key);
          const showInput = policyField || item.status === "missing" || draft !== undefined;
          const showStackPicks = item.key === "stack" && showInput;
          const showSuggest =
            showInput &&
            suggestion !== "" &&
            (draft ?? "") !== suggestion &&
            item.status === "missing";

          return (
            <li key={item.key} className={item.status}>
              <span className="gpmark">
                {item.status === "kept" ? "✓" : "·"}
              </span>
              <span className="gplab">{item.label}</span>
              <span className="gpval">
                {showInput ? (
                  <span className="gpedit">
                    <input
                      className="gpinline"
                      value={draft ?? (policyField ? item.value : "")}
                      onChange={setOverride(item.key)}
                      placeholder={suggestion || "type value"}
                      list={showStackPicks ? "gp-stack-presets" : undefined}
                      aria-label={item.label}
                      spellCheck={false}
                    />
                    {showStackPicks ? (
                      <span className="gpsugs">
                        {STACK_PRESETS.map((p) => (
                          <button
                            key={p.stack}
                            type="button"
                            className="gpsug"
                            onClick={() => setOverrideValue("stack", p.stack)}
                          >
                            {p.stack}
                          </button>
                        ))}
                      </span>
                    ) : null}
                    {showSuggest ? (
                      <button
                        type="button"
                        className="gpsug"
                        onClick={() => setOverrideValue(item.key, suggestion)}
                      >
                        use {suggestion.length > 42
                          ? `${suggestion.slice(0, 40)}…`
                          : suggestion}
                      </button>
                    ) : null}
                  </span>
                ) : (
                  item.value
                )}
              </span>
              <CrucibleVariantWarning field={item.key} value={draft ?? item.value} />
            </li>
          );
        })}
      </ul>
      <datalist id="gp-stack-presets">
        {STACK_PRESETS.map((p) => (
          <option key={p.stack} value={p.stack} />
        ))}
      </datalist>

      <div className="gprow" style={{ marginTop: 18 }}>
        <h3 className="gph3" style={{ margin: 0, flex: 1 }}>
          Generated file
        </h3>
        <CopyGenerated text={generated} />
        <button
          type="button"
          className="setupbtn"
          onClick={() => downloadMarkdown(generated, "GITHUB-PROJECTS.md")}
        >
          Download
        </button>
      </div>
      <pre className="gpout">{generated}</pre>

      <LocalFolderLines localFolder={merged.localFolder} />

      <p className="muted" style={{ lineHeight: 1.55 }}>
        The generated file is the whole per-repo contract — process (chains,
        labels model, PR conventions) lives once, in Vilya&apos;s{" "}
        <code>docs/project-tracking/GITHUB-PROJECTS.md</code>, which the
        pointer header cites.{" "}
        {canonMarkdown ? (
          <button
            type="button"
            className="setupbtn"
            onClick={() =>
              downloadMarkdown(canonMarkdown, "GITHUB-PROJECTS-canon.md")
            }
          >
            Download the process canon
          </button>
        ) : null}
      </p>
    </div>
  );
}
