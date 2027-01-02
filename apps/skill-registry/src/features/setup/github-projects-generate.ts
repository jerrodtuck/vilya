// Feature slice: setup — pure generate: slim config-only product file + canon pointer.

import type { GithubProjectsConfig } from "./github-projects-config";

const PLACEHOLDER = {
  owner: "<owner>",
  repo: "<owner>/<repo>",
  projectNumber: "<n>",
  projectId: "PVT_...",
  statusFieldId: "PVTSSF_...",
  stack: "<stack>",
  crucibleVariant: "vl-crucible-<stack>",
  testCommand: "<test command>",
  manualSmoke: "<manual smoke or live-only>",
  defaultBranch: "master",
  statusTodo: "<todo-id>",
  statusInProgress: "<in-progress-id>",
  statusBlocked: "<blocked-id>",
  statusVerifying: "<verifying-id>",
  statusDone: "<done-id>",
  typeFieldLine:
    "Type  (PVTSSF_...): Roadmap <id> · Epic <id> · Feature <id> · Bug <id> · Task <id>",
  priorityFieldLine:
    "Priority (PVTSSF_...): Critical <id> · High <id> · Medium <id> · Low <id>",
  areaLabels: "`area:<slice>`",
} as const;

const FIELD_LIST_RECIPE = `Get the Status field id + option ids in one shot:

\`\`\`bash
gh project field-list <n> --owner <owner> --format json \\
  --jq '.fields[] | select(.name=="Status") | {id, options: [.options[] | {name, id}]}'
\`\`\``;

const POINTER_HEADER = `# GitHub Projects — repo config

> **Config only.** Process — the daytime/chip chains, labels model, PR + merge
> conventions — is canonical in Vilya:
> \`docs/project-tracking/GITHUB-PROJECTS.md\` in the \`jerrodtuck/vilya\` repo,
> described at https://vilya.jerrodtuck.com/setup. Skills read **config** from this
> file and process from their own \`SKILL.md\`. Do not add process prose here — it
> goes stale.`;

function orPlaceholder(value: string, placeholder: string): string {
  const t = value.trim();
  return t === "" ? placeholder : t;
}

function backtick(value: string): string {
  return `\`${value}\``;
}

/** Code-ish cells: keep paste as-is when it already has backticks; else wrap. */
function codeValue(value: string, placeholder: string): string {
  const v = orPlaceholder(value, placeholder);
  return v.includes("`") ? v : backtick(v);
}

function buildConfigSections(config: GithubProjectsConfig): string {
  const so = config.statusOptions;
  const areaLabels =
    config.areaLabels.length > 0
      ? config.areaLabels.map((a) => backtick(a)).join(" · ")
      : PLACEHOLDER.areaLabels;

  const repoRows: [string, string, string][] = [
    [
      "Owner",
      backtick(orPlaceholder(config.owner, PLACEHOLDER.owner)),
      "your GitHub account/org (e.g. `jerrodtuck`)",
    ],
    [
      "Repo",
      backtick(orPlaceholder(config.repo, PLACEHOLDER.repo)),
      "the repo issues live in",
    ],
    [
      "Project number",
      backtick(orPlaceholder(config.projectNumber, PLACEHOLDER.projectNumber)),
      "`gh project list --owner <owner>`",
    ],
    [
      "Project id",
      backtick(orPlaceholder(config.projectId, PLACEHOLDER.projectId)),
      "`gh project view <n> --owner <owner> --format json --jq .id`",
    ],
    [
      "Status field id",
      backtick(orPlaceholder(config.statusFieldId, PLACEHOLDER.statusFieldId)),
      'see "Field ids" below',
    ],
    [
      "**Stack**",
      backtick(orPlaceholder(config.stack, PLACEHOLDER.stack)),
      "the repo's framework",
    ],
    [
      "**Crucible variant**",
      backtick(
        orPlaceholder(config.crucibleVariant, PLACEHOLDER.crucibleVariant)
      ),
      "the review skill installed in this repo",
    ],
    [
      "**Test command**",
      codeValue(config.testCommand, PLACEHOLDER.testCommand),
      "what `/vl-finish-feature` runs in step 1",
    ],
    [
      "**Manual smoke**",
      orPlaceholder(config.manualSmoke, PLACEHOLDER.manualSmoke),
      "how to launch the app for a hands-on pre-merge test (`/vl-merge-pr`); for hardware/live-only checks write `live-only` — those go through Verifying instead",
    ],
    // Keep unknown policy cells empty: regeneration must not invent tools or commands.
    [
      "**Migration tool**",
      config.migrationTool.trim(),
      "optional; the repo's migration tool, not a stack default",
    ],
    [
      "**Migration command**",
      config.migrationCommand.trim(),
      "optional; verified application command, or explicitly pending if not implemented",
    ],
    [
      "**Migration status**",
      config.migrationStatus.trim(),
      "optional; readiness, baseline constraints and owning follow-up issue",
    ],
    // Regeneration must not invent none/n/a for component policy either.
    [
      "**Component baseline**",
      config.componentBaseline.trim(),
      "library/design system, location and constraints (e.g. shadcn in src/components/ui); explicitly `none` if absent",
    ],
    [
      "**Custom component policy**",
      config.customComponentPolicy.trim(),
      "repo rule and authoritative approval record; explicitly `n/a` with why no special approval gate applies",
    ],
    // Merge authority is an operator decision: keep a recorded row exactly, never invent one.
    [
      "**Merge authorization**",
      config.mergeAuthorization.trim(),
      "optional; `none`, or the PR class plus a link to the operator-decided dated entry in this repo's `docs/DECISIONS.md` (see `/vl-merge-pr` Standing merge authorization); blank or `none` means no authorization",
    ],
    // A blank row stays blank: regeneration must not record that a merge does not deploy.
    [
      "**Merge deploys to production**",
      config.mergeDeploysToProduction.trim(),
      "optional; `no`, `yes`, or `yes — never under a grant`, which only the operator sets (see `/vl-merge-pr` Temporary operator grant); blank or no row is treated as `yes`",
    ],
    // An empty cell means the default folder name; regeneration must not write one.
    [
      "**Local folder**",
      config.localFolder.trim() === "" ? "" : codeValue(config.localFolder, ""),
      "optional; another name for the folder of local files that do not belong in git; blank or no row means `local/` (see the local files rule in `vl-handoff`)",
    ],
    // An empty cell means not recorded; regeneration must not guess a runner label.
    [
      "**CI runner labels**",
      config.ciRunnerLabels.trim() === "" ? "" : codeValue(config.ciRunnerLabels, ""),
      "optional; the `runs-on` labels for a private repository, for example `self-hosted, windows`; a public repository writes `hosted (public repository)` (see the CI runner rule in `vl-handoff`)",
    ],
    [
      "Default branch",
      backtick(orPlaceholder(config.defaultBranch, PLACEHOLDER.defaultBranch)),
      "`git remote show origin`",
    ],
  ];

  const repoTable = [
    "| Key | Value | How to get it |",
    "|-----|-------|---------------|",
    ...repoRows.map(([k, v, how]) => `| ${k} | ${v} | ${how} |`),
  ].join("\n");

  const statusBlock = [
    "```text",
    `Todo:         ${orPlaceholder(so.todo, PLACEHOLDER.statusTodo)}`,
    `In Progress:  ${orPlaceholder(so.inProgress, PLACEHOLDER.statusInProgress)}`,
    `Blocked:      ${orPlaceholder(so.blocked, PLACEHOLDER.statusBlocked)}`,
    `Verifying:    ${orPlaceholder(so.verifying, PLACEHOLDER.statusVerifying)}`,
    `Done:         ${orPlaceholder(so.done, PLACEHOLDER.statusDone)}`,
    "```",
  ].join("\n");

  const nativeBlock = [
    "```text",
    orPlaceholder(config.typeFieldLine, PLACEHOLDER.typeFieldLine),
    orPlaceholder(config.priorityFieldLine, PLACEHOLDER.priorityFieldLine),
    "```",
  ].join("\n");

  return [
    "## Repo config — fill this in per repo",
    "",
    repoTable,
    "",
    "Status option ids (fill after first setup):",
    "",
    statusBlock,
    "",
    "Native single-select fields on this board (beyond Status; labels remain what the",
    "skills read):",
    "",
    nativeBlock,
    "",
    FIELD_LIST_RECIPE,
    "",
    "### Area labels — define per repo",
    "",
    "Areas name *this* product's vertical slices. This repo's areas:",
    "",
    areaLabels,
  ].join("\n");
}

/**
 * Emit the slim product-repo GITHUB-PROJECTS.md: canon pointer + per-repo config
 * sections only. Process prose lives once, in Vilya's canonical file. Missing
 * fields become product-safe placeholders.
 */
export function generateSlim(config: GithubProjectsConfig): string {
  const parts = [
    POINTER_HEADER,
    "",
    buildConfigSections(config),
  ];
  return `${parts.join("\n").trimEnd()}\n`;
}
