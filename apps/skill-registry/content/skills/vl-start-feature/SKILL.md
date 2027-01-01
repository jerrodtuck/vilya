---
name: vl-start-feature
description: >-
  Kick off a new feature or work stream on any repo's GitHub Projects board. Use when the user says "start on FEATURE or BRIEF", "pick up issue #N", "begin the X work", "work the next thing", or points at an issue. Sets up the issue, branch, and consult-first flow; pairs with /vl-finish-feature.
codex-support: "codex-adapted"
codex-notes: "Separate Codex Planner owns kickoff; managed setup precedes implementation."
codex-invocation: "$vl-start-feature"
codex-prerequisites: "Repo config, issue and plan, git/GitHub access and managed-worktree tools."
---

# Start Feature (any stack)

## Recognizable chat name

At first seating/reseating, read and apply the shared
[seat and task naming contract](../vl-handoff/references/seat-naming.md).
Verify repo and actual role, preserve explicit human titles, and use supported
exact-ID rename/readback or the exact manual fallback. Reconcile handoff ownership
before canonical naming; titles grant no ownership or archival authority.

Apply the shared [local files rule](../vl-handoff/references/local-files.md) to each file that does not belong in git.

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.


## Dispatch preflight — fail closed

Before any brief, board mutation, checkout creation (including managed create_worktree), or spawn, require a fresh successful issue read with exact intended repo/number/URL and OPEN state (normalize CLI/REST casing). Reuse the current same-attempt read; extend existing reads with state/identity rather than duplicate API calls. CLOSED, unknown/malformed/wrong identity, auth or network failure stops before mutations. Queue filters, ready labels, board Status and priority overrides never substitute. Do not auto-reopen: the operator must reopen intentional closed work or use a new issue. Revalidate after pauses, handoffs and resumes. Workers recheck before implementation.

Apply the [vl-chip preflight recipe](../vl-chip/SKILL.md#tested-preflight-recipe) and carry the recorded issue identity, base and original-start evidence into the worker brief. Before implementation, resolve the brief base and record the actual original starting commit as full immutable SHAs. Check equality/ancestry against that original start, not a later worker HEAD. If the base is missing, diverged, history is incomplete or Git errors, stop and reconcile. For an ancestor base inspect full messages in brief-base..original-start, bounded to 256 commits; larger ranges stop for a scoped reconciliation. Exact local #N, owner/repo#N or matching GitHub issue URL references are possible duplicate signals: reconcile delivered substance, never assume shipped from a number alone. Do not match #690/#169 for #69 or another repo's reference. Resume with the recorded original start so worker commits are not misclassified as pre-existing shipped work.

## Local folder lines (#435)

At the start, read `.gitignore` and the agent instruction files (`AGENTS.md`, `CLAUDE.md` or the equivalent of the host) at the repository root.
The [local files rule](../vl-handoff/references/local-files.md#the-two-lines-of-a-repository) gives the two lines that each repository has.
If the `.gitignore` line or the pointer line is absent, report that and propose the change through the normal PR path.
Do not commit the lines by yourself. Site Setup generates both lines.
In the same report, offer the operator the old-file list of the repository (#438).
Follow the [adoption procedure](../vl-handoff/references/local-files-adoption.md).
Do not move or delete an old file without the operator's yes for that list.
When the two lines are present but the folder set is not complete, [create the folder set](../vl-handoff/references/local-files-adoption.md#step-3-create-the-folder-set).

## Codex desktop path

Use `$vl-start-feature` or read/apply this source. Architect/router/worker seats
do not acquire orch authority by invoking it. An already-dispatched worker verifies
its assigned checkout and follows its settled brief; do not create another tree or
re-plan. Codex orch follows shared issue/board rules (§1), architecture/fork/working
rules (§4–§5) and verify-routing content (§6), with these host replacements:

1. Complete the fresh OPEN/identity preflight above before board writes or managed
   checkout creation. Reuse sufficient settled plans. If planning is needed, enqueue needs:plan
   for the separate [$vl-plan-codex](../vl-plan-codex/SKILL.md) Planner. The Planner writes kickoff + verify plan + settled forks,
   then removes needs:plan and adds plan:ready. The orch consumes the plan without replanning.
   Return plan gaps and exhausted repairs to that Planner. Do not silently fill them.
   New sidebar chats need explicit human request. Use exposed Codex tools only.
   Idle recurring intake needs an explicitly authorized automation; active-turn waits do not persist.
2. Inspect `list_artifacts` for a suitable existing managed worktree. Otherwise
   fetch/resolve the intended base and call exposed `create_worktree` with an
   **explicit starting ref** and `allowAsync: true`. The default is not necessarily
   the current branch. Await readiness with `get_worktree_creation_status`. If
   registration fails, use `attach_worktree` on the returned workspace directory.
   Never recreate or delete a possibly viable checkout to evade registration.
3. At the returned absolute path verify `git rev-parse --show-toplevel`, HEAD,
   branch and status. Create `codex/<issue>-<slug>` from that explicit base if new;
   reuse the assigned branch when resuming. Record base SHA and path in the private
   brief, not public issue comments containing local user paths.
4. Verify ignored setup. Local managed creation may apply `.worktreeinclude`; do
   not assume it happened. Where needed, use the repo's existing
   `scripts/apply-worktreeinclude.ps1 -Source <main-clone> -Dest <worktree>` or
   `scripts/apply-worktreeinclude.sh --source <main-clone> --dest <worktree>`.
   Use explicit absolute source/destination. The existing helper can overwrite
   destination files: inspect its dry-run and compare planned targets first. Run it
   only when targets are absent or verified identical; otherwise preserve the
   existing setup and report the conflict instead of overwriting. Never expose
   or stage private settings/secrets. Do not infer Codex models from Claude settings.
5. Dispatch through [vl-chip Codex path](../vl-chip/SKILL.md#codex-desktop-dispatch).
   Subagents share the workspace: every worker command/read/write must explicitly
   target the assigned worktree. Spawning alone provides no checkout isolation.

Do not execute the other-host worktree/model/monitor procedures in §2–§3 below.
Codex unattended execution is deferred.

> **Scope:** Internal dev-process skill for a VSA-structured product repo. Companion:
> [/vl-finish-feature](../vl-finish-feature/SKILL.md). Plan loop for chip-flow:
> [/vl-plan](../vl-plan/SKILL.md). Tracking model + this repo's project ids/labels:
> `docs/project-tracking/GITHUB-PROJECTS.md`.

All repo / project / label values come from this repo's `GITHUB-PROJECTS.md` **Repo config** block.
If the repo isn't already known, detect it:
`gh repo view --json nameWithOwner -q .nameWithOwner`.

## 1. Get the issue — it is the brief

- **Arguments name an issue #** → `gh issue view <n> --repo <owner>/<repo>`.
- **No issue yet** → create it, then add it to the board explicitly:
  ```bash
  owner_repo='<owner>/<repo>'
  url=$(gh issue create --repo "$owner_repo" --title "<title>" --body "<context>" \
    --label type:feature --label priority:high --label area:<slice>) || exit 1
  issue_number=${url##*/}
  case "$issue_number" in ''|*[!0-9]*) echo 'STOP: invalid created issue number' >&2; exit 1;; esac
  expected_url="https://github.com/$owner_repo/issues/$issue_number"
  [ "$url" = "$expected_url" ] || { echo 'STOP: wrong created issue URL' >&2; exit 1; }
  state_identity=$(gh issue view "$issue_number" --repo "$owner_repo" \
    --json state,number,url --jq '[ (.state | ascii_upcase), (.number | tostring), .url ] | @tsv') || exit 1
  expected_identity=$(printf 'OPEN\t%s\t%s' "$issue_number" "$expected_url")
  [ "$state_identity" = "$expected_identity" ] || { echo 'STOP: issue not confirmed OPEN with exact identity' >&2; exit 1; }
  gh project item-add <project-number> --owner <owner> --url "$url"
  ```
  Use the owner, project number, and `area:*` labels from
  `docs/project-tracking/GITHUB-PROJECTS.md`.
  Defect → `type:bug`; feature → `type:feature`; multi-stream → `type:epic` with sub-issues.
  **Issue body:** present-tense facts with evidence. Planned work is scope ("this issue adds
  X"), never an existing artifact ("X exists" / "#N shipped Y"). When naming another issue's
  deliverable, state that issue's **actual current status, checked at write time**. An
  aspirational body is a false record the moment it is filed.
- Extends an in-flight epic → link as **sub-issue** (`addSubIssue`).
- Ambiguous which issue → ask.
- Only after the fresh OPEN/identity gate, move to **In Progress** (or **Blocked** if kickoff is stuck on an external dependency).
  Board Status edits are **best-effort / rate-limit aware** — when `graphql.remaining == 0`,
  skip the project edit and note status on the issue instead (see GraphQL quota note in
  `GITHUB-PROJECTS.md`).

## 2. Set up the worktree

1. Fetch the default branch (`git remote show origin` if unsure it's `master`/`main`); branch
   `feat/<issue#>-slug`, `fix/<issue#>-slug`, or `docs/<issue#>-slug`.
   `git config core.longpaths true` on Windows / a new worktree.
   - A worktree for an issue has the name `<issue#>-<slug>` in the worktree folder of the host:
     - Claude Code: `<main-clone>\.claude\worktrees\<issue#>-<slug>`
     - Cursor daytime: `%USERPROFILE%\.cursor\worktrees\<repo>\<issue#>-<slug>`
     - Codex: a managed worktree. There is no folder rule.
   - The Claude Code host selects the worktree and branch name of a `spawn_task` chip. That name
     can stay `claude/*`. The chip title starts with the issue number ([/vl-chip](../vl-chip/SKILL.md) §1).
   - Prefer never coding in the main clone when a parallel stream exists.
2. **Apply `.worktreeinclude`** after `git worktree add` (Cursor orch / bare git path). Claude
   Code copies that file natively; Cursor's `.cursor/worktrees.json` only runs when Cursor
   creates the tree. From the **main clone**:
   - Windows: `powershell -NoProfile -File scripts/apply-worktreeinclude.ps1 -Dest <worktree> -Source <main-clone>`
   - Unix: `bash scripts/apply-worktreeinclude.sh --dest <worktree> --source <main-clone>`
   Prefer explicit paths in `.worktreeinclude` (`.env.local`, etc.). Copy only — no symlinks.
3. Non-trivial design → `docs/specs/<slug>.md` linked from the issue (design doc, not tracker).
   Include **`Created: YYYY-MM-DD`** and the owning issue link in the spec body.
4. Read the real architecture around the change — prefer the owning **vertical slice**. Do not
   invent layer-cake or dumping-ground folders (.NET `Controllers/`·`Services/`·`Repositories/`, or
   a flat `components/`·`utils/` in JS/TS) for a feature.

## Codex policy precedence (#380)

For Codex, the separate Planner owns planning. This supersedes the #356 orch-owned
planning exceptions below. Claude Code and Cursor keep their existing routes.
Codex separate review is optional for a concrete unresolved risk. Preserve the stack
crucible and operator merge authority. Do not dispatch a replacement mandatory review phase.

## Efficient orchestration (#356)

Read and apply the full [accepted worker completion contract](../vl-orch-codex/references/model-routing.md#accepted-worker-completion-368). Define the accepted unit boundary in the brief. Keep related review/repair continuity until acceptance; then return compact result/evidence and needed environment/ownership state, and give unrelated work a new compact brief. Completion does not authorize archival, deletion or unsupported context release.

On Claude Code/Cursor, the existing #356 scoped route can reuse a sufficient settled issue plan
without a planning delegate. On Codex, reuse sufficient plans and return new gaps to the separate Planner. Read and apply the full [efficient coordination contract](../vl-orch-codex/references/model-routing.md#efficient-coordination-356)
for compact complete source-linked briefs, initial full review versus repair delta plus
affected boundaries, exact head/gate provenance, required gates once with justified
repeats, bounded output and quiet waits/backoff with active-task persistence.
It preserves all identity/base, authority, smoke, applicable-review and repair stops.
Other operators retain configured defaults; host model choices and active/resumed pins
change only through scoped human authorization, never by importing another host's tier.
Astra escalation requires a named unresolved consequential architecture/security question
and concrete uncertainty/risk rationale, not a topic label; xhigh also needs hard-analysis
justification. Codex review is optional for a concrete unresolved risk, using Sol/high when requested.

At a completed worker unit choose continue, built-in Compact, or recommend fresh chat.
For fresh chat, save and link [`vl-handoff`](../vl-handoff/SKILL.md) first.

## 3. Plan phase → then execute phase

**Claude Code/Cursor chip-flow / multi-session:** For the operator who adopted #356, reuse settled plans
and let orch fill routine bounded gaps without another planning agent. Other operators
retain their existing **[/vl-plan](../vl-plan/SKILL.md)** route and configured host models;
no orchestrator `/model` ritual is introduced.

1. Sections 1–2 still run here: issue, board Status, worktree, branch.
2. If the issue needs a planning pass, enqueue **`needs:plan`** (or invoke `/vl-plan` on a
   named issue) only when that separate route is necessary. Under #356 orch may record
   routine bounded detail directly, retaining the same kickoff/verify artifacts and gates.
3. When you enqueue `needs:plan`, arm a **board Monitor** for that issue watching
   `plan:ready` and/or the plan kickoff comment. Same doctrine as chips (side channel +
   host monitor — Claude **Monitor tool**, or Cursor background shell with
   `notify_on_output` on REST). Do **not** monitor the Planner process. Planner is not a chip.
4. **Daytime skip:** when the issue is already clear (attended judgment), you may chip or
   hand a worker the build **without** waiting for `plan:ready`. Use Planner when scope,
   verify plan, or forks need a planning pass.
5. **Execute phase** runs in the chip/worker only after the plan is settled (or after the
   daytime skip).

**Single-session footnote** (one session both plans and builds — solo daytime, no chip /
Planner): keep a narrow plan→execute handoff inside this skill.

1. **Plan first** — produce the verify plan (step 6) and any design-fork consult; write the
   kickoff comment on the issue; **do not implement yet.** Same artifacts whether you plan
   in Agent chat, Cursor Plan mode (optional IDE helper — needs a human accept if you use
   it), Claude Code, or Cursor CLI (`--mode=plan`).
2. **Stop for model switch** (daytime) — after the plan is written, ask the operator to
   switch to the **execution model** before coding. Skip the stop when (a) a
   headless one-model run — planning is already locked via the issue body
   and `plan:ready`, stay on that single model for the whole run; or
   (b) the operator already planned on the model they will build with.
3. **Execute** — implement only after the plan is settled.

Planning vs execution **models** are an operator UI choice (Cursor or Claude Code picker),
never stored in `GITHUB-PROJECTS.md`. Skills cannot switch the picker; they only produce
artifacts and soft-ask for a handoff. Standing Planner sessions are expected on Fable;
orchestrator + chips stay on Sonnet.

## 4. Consult at decision forks — before implementing

For scoped/complex work, surface 2–3 viable mechanisms, their costs, and silent breakages.
Recommend one.

- **Daytime:** wait for the operator's call.
- **Under a timed grant:** post the options + recommendation on the issue. The
  [operator grant](../vl-orch-codex/references/operator-grant.md#decisions) says who picks and what the orch does meanwhile.

Trivial work → build.

### Investigate-first / hard-stop (unknowns)

When **step 1 is an unknown** (SDK surface, third-party behavior, unverified runtime fact), mark
the gate so the chip cannot talk itself into implementing:

| Mode | Marking | What the kickoff / brief must say |
|------|---------|-----------------------------------|
| **Daytime / attended** | Explicit **Investigate-first / hard-stop** section in the kickoff (Planner writes it in chip-flow; this skill writes it in the single-session footnote) | The stop is **non-negotiable**: investigate → post findings + 2–3 options with costs + recommendation on the issue → **hard stop** → wait for the operator's pick on the issue (or attended relay) → then implement. Do **not** soften to optional wait. Do **not** auto-pick the "obvious" option. |
| **Under a timed grant** | The same kickoff section | Same options comment + recommendation; stop. The [operator grant](../vl-orch-codex/references/operator-grant.md#decisions) says who picks. |

This gate does **not** replace Planner for ordinary `plan:ready` issues. Planner's own fork rules
(finish with consult notes vs stop at `needs:decision` when the plan cannot finish) stay as in
[/vl-plan](../vl-plan/SKILL.md). Investigate-first is for execute-time unknowns whose step 1 must
run before a real choice exists — see [/vl-chip](../vl-chip/SKILL.md) §2a.

## 5. Working rules

- **The issue is the shared state.** Progress in issue comments / PR body — not markdown trackers.
- **New defect mid-work** → new Bug issue (`/vl-update-docs`), link it, keep going.
- Do **not** edit `docs/project-tracking/GITHUB-PROJECTS.md` on a feature branch unless this issue
  is about that config.
- **CI workflows:** when you add or change a file under `.github/workflows/`, apply the [CI runner rule](../vl-handoff/references/ci-runners.md).
- **VSA non-negotiable:** feature logic lives in its slice; the shared kernel holds
  contracts/primitives only; no coupling across product or feature boundaries (in .NET, no
  `ProjectReference` into a sibling product; in JS/TS, no cross-feature internal imports).
- **The crucible is mandatory.** Run the skill that the **Crucible variant** row of the Repo config names. If the row is blank or names no installed skill, stop and report it.
  The run in [/vl-finish-feature](../vl-finish-feature/SKILL.md) step 5, after the rebase, is the required run.
  You can also run it after implementation and green tests. That is the earlier run.
  A PR opens and merges at `Ready`, as the [result table](../vl-handoff/references/code-structure.md#results) says.

## 6. Verify plan up front — including merge routing

Read and apply the [shared impact and verification contract](../vl-plan/references/impact-verification.md).
Keep its impact map, earliest feasible integration and check selection in the existing issue plan.

State how the feature will be verified, **on the issue** (kickoff comment), so finish and merge
read it instead of re-deciding. In chip-flow, that kickoff is written by [/vl-plan](../vl-plan/SKILL.md);
in the single-session footnote, this skill writes it.

- Starting state, actual UI/API/CLI action, and observable result for each behavior.
- The smallest complete workflow to exercise early, before isolated test expansion.
  Verify affected persistence and integration boundaries. If the workflow fails, return to implementation.
- Tests for distinct acceptance behavior or credible regressions/failures. Use the smallest sufficient set.
  Avoid implementation-mirroring assertions, redundant permutations, arbitrary coverage targets and test-count goals.
  Broader coverage requires a concrete failure or unresolved risk.
- Exact blocker and remaining obligation if runtime is unavailable: report workflow not verified.
  Green isolated tests cannot satisfy missing product evidence. Keep acceptance pending.
- Which applicable test projects / suites.
- **Merge routing** — one of:
  - `tests-only` — automation proves affected behavior at the appropriate functional boundary;
    source/metadata/packaging checks cannot prove rendering, interaction, persistence or integration.
    A narrow pure-function change needs no invented UI smoke; PR will use `Closes #`.
  - `local-smoke` — a hands-on check is owed but runs locally (launch the app, drive the flow);
    exercise the smallest complete workflow early and retain any declared operator confirmation **pre-merge** via `/vl-merge-pr`; PR still uses `Closes #`.
  - `live-only` — verification needs the live / deployed system (hardware, brokers, real CygNet);
    PR will use `Refs #` → **Verifying** → Done after live confirmation.
- When step 1 is an unknown: the **Investigate-first / hard-stop** section (§4) — non-negotiable
  stop after findings + options; daytime waits for the operator pick; under a timed
  grant, the [operator grant](../vl-orch-codex/references/operator-grant.md#decisions) says who picks.
- When the kickoff relays a certificate, exclusion list, baseline, or "known" constraint: state it
  as a **prior** — **never** mark it binding against the implementer's direct measurement.
  Context order: `direct measurement > dated ruling > record prose > recency/salience`. On
  contradiction the chip **STOPS** and raises it ([/vl-chip](../vl-chip/SKILL.md) §2c).
- When the kickoff carries a **load-bearing constant** or **standing directive** from another
  session: keep constants as approximations until operator-direct or measured confirmation (a
  hedge marks a non-constant); relayed directives use comply-then-verify (safe/cheap) vs
  verify-before-comply (destructive/risk-expanding); record the evidence channel
  (`operator-direct` · `measured` · `relayed via <session>`) — [/vl-chip](../vl-chip/SKILL.md) §2d.
- Kickoff restatements follow the same **present-tense facts** rule as the issue body (§1) —
  planned work as scope; referenced issues get **actual current status, checked at write time**.

Then build (after the daytime execution-model handoff when it applies — and only after any
investigate-first pick is recorded). Close path: **tests green →
`/vl-finish-feature` (required crucible run and repairs) → operator merges via `/vl-merge-pr`**.

## New-model recalibration

Apply this section only when the operator asks about a newly released model or a
routing recalibration. Route execution to the Vilya Codex orchestrator and require
it to read the full model routing and repair contract at `../vl-orch-codex/references/model-routing.md` in full.
This skill keeps its normal lane and grants no paid API, deployment or publication
authority.

Screen current independent benchmark evidence and official model capabilities and
pricing before running Vilya tests. Challenge the lowest applicable proven seat first.
Run only the smallest matched fixture needed to test what external data cannot show:
skill adherence, repair rate, accepted workflow cost or native Codex transfer. Promote
only after accepted evidence and focused native confirmation; ties, incomplete runs
and exhausted limits keep the incumbent.

The website is the evidence and policy surface, not a paid-execution control. Keep
credentials and launches operator-only. Publish the sanitized result, limitations and
routing change on `/evaluation`; update affected skills only when evidence changes the
route. This avoids repeating a full model tournament for every release.
