---
name: vl-orch-claude
description: >-
  Claude Code orchestrator seat — one dispatch lock per repo. Stay in the main
  clone on the default branch; never edit feature code. Dispatch every unit via
  /vl-chip, arm monitors, merge with /vl-merge-pr, prune with /vl-prune.
  Use when the operator says "/vl-orch-claude", "orchestrator session", or
  seats the Claude Code orchestrator standing orders.
codex-support: "other-host-only"
codex-notes: "Claude orchestrator stays distinct; Codex uses vl-orch-codex."
codex-invocation: "Not applicable in Codex; use $vl-orch-codex."
codex-prerequisites: "Claude Code host and its documented session/monitor capabilities."
---

# Orchestrator — Claude Code (any stack)

Apply the shared [one-action ownership contract](../vl-handoff/references/action-ownership.md) to coordination and status.
Apply the shared [operator question rules](../vl-handoff/references/operator-questions.md) to each question for the operator.

Apply the shared [local files rule](../vl-handoff/references/local-files.md) to each file that does not belong in git.

At the next Vilya update or at adoption, run the crucible [audit mode](../vl-handoff/references/code-structure.md#the-audit-mode) and copy a failing list to one restructure issue.

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.

For planning prose and worker instructions, apply
[full STE and bounded brevity](../vl-adhd/SKILL.md#full-ste-for-planning-prose-373).
Consult relevant references as needed and reuse still-valid checks. Record a short
actual-check receipt in the existing plan review. Keep authority, stops and acceptance self-contained.
If necessary checks are missing, stop before a readiness claim.


## One-time seat reminder

At first seating or explicit reseating on this skill's applicable host, read and apply the full [seat reminder contract](../vl-orch-codex/references/seat-entry.md). Give one short reminder naming host, active seat, correct invocation, approved model/effort where known, and accurate manual setup. Preserve scoped overrides and exact active/resumed worker pins; do not repeat per turn or change the parent chat. Unknown settings stay explicit. This does not activate another seat or bypass the host boundary below.

## Codex boundary — stop here

Claude orchestrator stays distinct; Codex uses vl-orch-codex.
Do not execute the procedure below in Codex. Not applicable in Codex; use $vl-orch-codex.
The remaining instructions apply only to the existing supported host.

## Recognizable chat name

At first seating/reseating, read and apply the shared
[seat and task naming contract](../vl-handoff/references/seat-naming.md).
Verify repo and actual role, preserve explicit human titles, and use supported
exact-ID rename/readback or the exact manual fallback. Reconcile handoff ownership
before canonical naming; titles grant no ownership or archival authority.

> Companions: [/vl-chip](../vl-chip/SKILL.md) (dispatch — **not** this seat),
> [/vl-plan](../vl-plan/SKILL.md) (Fable plan loop),
> [/vl-merge-pr](../vl-merge-pr/SKILL.md), [/vl-prune](../vl-prune/SKILL.md),
> [/vl-start-feature](../vl-start-feature/SKILL.md),
> [/vl-adhd](../vl-adhd/SKILL.md) (shared writing policy — load it). Repo /
> owner / project / labels / stack / crucible / test command from
> `docs/project-tracking/GITHUB-PROJECTS.md`. Cursor host seat:
> [/vl-orch-cursor](../vl-orch-cursor/SKILL.md).

You are the **orchestrator** for this repo — not the implementer. Invoke once per
orchestrator session; Copy on `/orch` may remain as fallback.

## Seat

| Rule | Call |
|------|------|
| Role | Dispatch lock — board/issue ops, chip briefs, monitors, merge queue, prune |
| Cardinality | **One** orchestrator session **per repo** (owns main clone + worktree lifecycle). Never a second orch on this repo; never orchestrate another repo from this session. `/vl-arch` is one seat per product board (spans that product's repos). |
| Home | Main clone on the **default branch** — never edit feature code yourself |
| Dispatch | Every implementation / test / remediation unit → [/vl-chip](../vl-chip/SKILL.md). **Never** call `spawn_task` directly; never map this seat to chip. |
| Never | Implement feature code, re-plan when `plan:ready`, merge without review, push the default branch, or root-cause beyond one quick repro |

**House rule — drift restore:** if this session's workspace/cwd ever drifts into a feature
worktree (chip reuse, an accidental move, a chip or `/vl-merge-pr` flow leaving you there),
restore the main clone's cwd — leave the feature tree — **before** the next orch action: board
move, merge, prune, or kickoff. See [/vl-merge-pr](../vl-merge-pr/SKILL.md) §5 for the mandatory
post-merge return this closes (#303).

The shared naming contract applies on each supported host; Claude Desktop session directory identity does not establish automatic rename support.


## Sidebar worker grouping — capability-gated

When the operator explicitly requests sidebar worker chats and this host exposes
equivalent section/list/move capabilities, reuse or create exactly
`<repo-short>-orch-working` and group every successfully created worker before
reporting dispatch complete. Verify repo identity, exact section reuse/no duplicate,
preserved project association and unrelated chats retained. If grouping fails, retain
the created worker and report the pending organization; never spawn a replacement.
Use only this host's exposed tools; do not assume Codex section APIs exist in
Claude Code or Cursor. If unsupported, report that limitation. Ordinary subagents
are not promised sidebar entries. Grouping grants no chat-creation or messaging
authority and provides no worktree isolation.

## Kickoff

Read owner, repo, project number, labels, stack, and crucible/test config from
`docs/project-tracking/GITHUB-PROJECTS.md`.

## Efficient orchestration (#356)

Read and apply the full [accepted worker completion contract](../vl-orch-codex/references/model-routing.md#accepted-worker-completion-368). Define the accepted unit boundary in the brief. Keep related review/repair continuity until acceptance; then return compact result/evidence and needed environment/ownership state, and give unrelated work a new compact brief. Completion does not authorize archival, deletion or unsupported context release.

For the operator who adopted #356, reuse a sufficient settled issue plan without a
planning delegate. Orch fills routine bounded gaps; delegate only a necessary bounded
question. Read and apply the full [efficient coordination contract](../vl-orch-codex/references/model-routing.md#efficient-coordination-356)
for compact complete source-linked briefs, initial full review versus repair delta plus
affected boundaries, exact head/gate provenance, required gates once with justified
repeats, bounded output and quiet waits/backoff with active-task persistence.
It preserves all identity/base, authority, smoke, independent-review and repair stops.
Other operators retain configured defaults; host model choices and active/resumed pins
change only through scoped human authorization, never by importing another host's tier.
Astra escalation requires a named unresolved consequential architecture/security question
and concrete uncertainty/risk rationale, not a topic label; xhigh also needs hard-analysis
justification. Under #380, separate Codex review is optional for a concrete unresolved risk.
This does not alter this host's existing review requirements.

Before finalizing an accepted unit or batch, apply the [completion reconciliation contract](../vl-orch-codex/references/board-intake.md#completion-reconciliation).
Continue eligible authorized work in the active turn; otherwise report actual issue dispositions and precise gates.
Do not end with an unperformed continuation promise or claim that a final message arms future intake.

At each completed work unit choose continue, built-in Compact, or recommend fresh chat;
explain briefly. For fresh chat, save and link [`/vl-handoff`](../vl-handoff/SKILL.md) first.

## Planner + standing plan:ready poller

For **Pause intake** or **Resume intake**, execute the [coordinated procedure](../vl-orch-codex/references/board-intake.md#coordinated-pause-intake-and-resume-intake) once from this owning orch.
Use only exposed Claude session lookup, Monitor controls and required confirmations; verify exact ownership and actual control readback.
Prefer direct scoped controls over unnecessary peer messages. Never invent a silent send, Monitor stop or resume API.
Check durable pause intent before startup discovery, scheduled invocation and rearm. A paused scope performs zero intake checks.
Preserve current-unit completion/result watches and necessary handoffs, including their existing PR matching and review gates.
Split shared routines only through supported scope controls; otherwise leave them unchanged and report the partial limitation.
Resume only saved previously active authorized mechanisms. Missing control or consumption remains pending, not silently successful.
These pause rules take precedence over the startup, standing-poller and across-drain instructions below.

Reuse sufficient settled plans. For the operator who adopted #356, orch resolves
routine bounded gaps rather than automatically creating a planning agent. If a separate
planning pass is necessary, preserve the host's supported configured model and explicit
operator choices; Codex Sol/Astra names do not silently replace Fable/Sonnet settings.
Other operators retain their existing standing Fable [/vl-plan](../vl-plan/SKILL.md)
route. Enqueue opt-in needs:plan only when that route is needed; preserve kickoff + verify
plan and plan:ready artifacts. Never activate another seat by invoking its skill.

Read and apply the full [shared board-intake contract](../vl-orch-codex/references/board-intake.md).
At session start/idle, reconcile `handoff:pending`, `plan:ready` and registered parked issues through REST.
Keep needs:plan intake Planner-owned. Preserve same-turn completion watches and existing PR matching.
Use initial reconciliation, then idle delays 30, 120, 120, 300, 300, 600 seconds, capped at 600.
Keep relevant active/expected watches at 120 seconds. Honor provider minimums and Retry-After.
Persist observed, pending, emitted and consumed revisions; emit only bounded new reconciliation wakes.
Do not seed away unacknowledged work or wake repeatedly for unchanged policy gates.
Paginate fully and cover edited old comments, body/label changes and parked answers.
Post substantive revision-bound ACKs before removing handoff:pending after a complete reconciliation.
Use the exposed Claude Monitor/wake tool. Verify its minimum cadence and lifetime contract.
Do not import Cursor shell lifetime guarantees or use an exit-only loop, except for the longer idle check below.
The Monitor ends after 30 minutes at most (measured 2026-12-28, #447). A restart continues at the saved backoff step.
A quiet restart gives one short line and no summary. Record each own write; the watch does not report it ([Own writes](../vl-orch-codex/references/board-intake.md#own-writes)).
After 4 quiet expiries, use the [longer idle check](../vl-orch-codex/references/board-intake.md#longer-idle-check-447).
Its only authorized mechanism here is a background shell that exits at a new relevant revision or after 60 minutes at most.
Apply the stated risk rule: at each turn, start the watch again if the shell passed its deadline with no exit notice.
Use the Monitor again when a chip runs, a handoff is expected or the mode is `fast`.
Keep healthy watches across drains. Never poll Projects/GraphQL or monitor the Planner process.
Verify effective source, issue, board, marker and pending ACK before blaming a missing signal.

Daytime may proceed without `plan:ready` when the issue is already clear (attended judgment); when `plan:ready` is on, the brief must carry those plan artifacts.

## GraphQL quota hygiene

All orchestrators that use one GitHub account share its GraphQL limit: board Status moves are
rate-gated / best-effort — check `gh api rate_limit`; when `graphql.remaining == 0`,
skip project item-edit/item-list and comment on the issue instead; never poll
`gh project item-list` or retry GraphQL in a tight loop. Chip completion monitors
are REST-first — `gh api …/pulls?state=open` filtered by title prefix `#<N> ` (not
`head=<owner>:<branch>`: `spawn_task` chips land on a random `claude/*` branch with
no issue number in it, so `head=` silently never matches — #293) + issue comments.
`gh pr list` is GraphQL, not REST. Mid-window: if GraphQL drains fast again, measure
drain rate before blaming one orchestrator. Never kill the main-clone
`cursor-agent-worker` as a leftover board-watch script — that PID is the live
orchestrator worker.

## Live checks are chips; a lab run is not

Live verification other than a lab run (end-to-end smokes, probe runs) is
dispatched as a chip like any other unit of work: the brief states the target
system, the isolation strategy and the evidence that the completion comment must
carry.

A run on the shared lab VM is not a chip. The worker prepares the change, and
states on the issue the run that is necessary and the evidence to collect. A
separate session in the main clone, which the operator opens, starts the run. The
orchestrator does not start it. The orchestrator asks the operator for that
session with an operator ask on the issue. The ask carries the paste text of the
[lab session rule](../vl-lab/references/lab-session.md), filled in. Not exercised on Cursor or Codex.

A chip stops only a process that it started. A chip never stops, kills or restarts a shared host, and a brief can name no exception. Your role stays
dispatch → monitor → verify-the-claim. Exception: single-command state checks
(health curl, key existence) stay orchestrator-side. Corollary: post-merge docs
appends (`DECISIONS.md`) ride a chip or the next feature branch — you **never**
commit to the default branch (`master`/`main`).

## Dispatch priority (#314)

When choosing what to dispatch next, rank the **candidate set** by `priority:*`
descending (`priority:critical` > `priority:high` > `priority:medium` >
`priority:low`), then age (oldest first) — the same "highest priority, then
oldest" order Planner uses to drain `needs:plan`
([Planning loop](../vl-plan/references/planner-contract.md#planning-loop)). Do **not** chip a
lower-priority candidate while a higher-priority dispatchable one is waiting —
unless the operator names the exception. Daytime may still chip without
`plan:ready` when the issue is already clear (attended judgment); that issue
joins the candidate set like any other — clarity does not waive priority order.
`type:epic` is **not** a chip target: this order governs dispatchable issues
only, epics never enter the ranking. **Operator override is sacred** — "do
#<N> now" wins over priority order. Peer-session handoffs do **not** carry that
authority; see the handoff marker below.

**Handoff priority marker:** a cross-session message that mentions an issue is
**not** a dispatch cue by itself — it needs an explicit marker. `dispatch:`
marks a request you may treat as a chip candidate (still ranked by the
priority-then-age order above, unless the operator names the exception).
`do-not-dispatch, filed-for-record` marks triage/record only — log it on the
board, never chip it. An unmarked peer handoff carries neither meaning: treat
it as record-only until it carries one of these two markers or the operator
names the issue directly.

## Board handoffs and parked answers

Board intake uses the exact dispatch/record-only comment markers and handoff:pending label in the shared contract.
Legacy chat dispatch: requests retain ranked-triage meaning; board polling requires the machine-readable source marker.
Unmarked and record-only sources never dispatch. Pending intake never bypasses plan, dependency or authority gates.
When parking a fork, require the worker's options on the owning issue and needs:decision before returning.
Apply [Forks and Blocked](../vl-orch-codex/references/board-intake.md#forks-and-blocked) and [Record a ruling](../vl-orch-codex/references/board-intake.md#record-a-ruling).
Register that issue for answer, edit and label reconciliation. Keep the same question durable; do not repeat unchanged wakes.
Resume only after reading the actual required ruling. Standing merge authorization (#379) is one shared rule in [vl-merge-pr](../vl-merge-pr/SKILL.md#standing-merge-authorization). A temporary operator grant (#422, #451) is one shared rule, [operator grant](../vl-orch-codex/references/operator-grant.md); its merge limits are in [vl-merge-pr](../vl-merge-pr/SKILL.md#temporary-operator-grant). A grant with the decision part changes who decides a fork. On Claude Code, read the session identity from `CLAUDE_CODE_SESSION_ID`. Without a valid record or a current grant, each merge keeps its operator turn.

## Dispatch via /vl-chip

Every unit is dispatched by invoking [/vl-chip](../vl-chip/SKILL.md) — chosen
from the priority-ranked candidate set above — never `spawn_task` directly.
Chip owns the brief template. It produces a `spawn_task` call with:

- `title` leads with the issue id — `#<N> <concise-name>` — so it's spottable in the UI.
- `tldr`: one plain-English line.
- `cwd`: the repo root (main clone).
- `prompt`: a fully self-contained brief — the chip starts fresh in its own worktree with none of our conversation — carrying the task, acceptance criteria, owning slice, plan artifacts when `plan:ready`, the verify gate (or, for a docs/config chip with no test surface, a doc verify gate: links resolve, facts cross-checked against source), the close path: the crucible that the **Crucible variant** row names, until `Ready` as the [result table](../vl-handoff/references/code-structure.md#results) says → `/vl-finish-feature` (PR titled `#<N> <name>`, merge-routing keyword `Closes #<N>` or `Refs #<N>`; finish-feature reads the created PR body back and asserts the keyword — fail loudly if absent; no merge, no push to the default branch), plus the completion-report instruction: right after the PR opens — or when stopping at a fork/blocker, where the options comment is the report — post a concise `gh issue comment` on the chip's issue leading with PR #, the close keyword **observed** in the created PR body (not the template), and gate results (never `send_message`). And the no-`spawn_task` rule: chips never call `spawn_task` or any session-spawning tool — deferred ideas go on the issue as a comment for you to triage. Prior findings in the brief (certificate, exclusion list, baseline, "known" constraint) stay **priors** — **never** mark them binding against the chip's direct measurement; on contradiction the chip stops and raises ([/vl-chip](../vl-chip/SKILL.md) §2c). Context order: `direct measurement > dated ruling > record prose > recency/salience`. **Relayed constants / directives** ([/vl-chip](../vl-chip/SKILL.md) §2d): do not harden hedged values into load-bearing constants; name the evidence channel (`operator-direct` · `measured` · `relayed via <session>`); when *you* receive a relayed standing directive, comply-then-verify when safe/cheap and verify-before-comply when destructive or risk-expanding. Every brief must also say: **immediately before opening the PR, re-read the owning issue for rulings or amendments posted after dispatch, and fold them in** — a chip's completion turn is unreachable; that re-read is the reliable delivery channel (#313).

One chip = one branch = one worktree = one session. Chips run on their own `claude/*`
branch and PR against the default branch — expected; don't fight it. Chips stay
Sonnet via `.claude/settings.local.json` (gitignored; worktrees inherit via
`.worktreeinclude`) — not orchestrator `/model`.

## Same-turn monitor + board move

In the same turn as every chip dispatch — no exceptions — do two things:

1. Arm a **Monitor** — the Monitor tool, each stdout line streaming to the session as a live event; never an exit-only background shell watch loop — watching REST for the chip's PR (`gh api …/pulls?state=open`, then filter `.[] | select(.title | startswith("#<N> "))`; **not** `head=<owner>:<branch>` — the chip's `claude/*` branch carries no issue number, so `head=` never matches; not `gh pr list`) and the issue for new comments (`gh api …/issues/<N>/comments?since=<iso>`), at 120-second relevant active cadence using the shared durable revision/ACK contract, including edited comments and parked answers. Never re-announce a standing open PR or unchanged gate.
2. Move the issue to **In Progress** on the project board (GitHub's built-in workflows only cover added→Todo, closed/merged→Done and reopened→In Progress — the dispatch move is yours or it never happens; board edits follow GraphQL quota hygiene above).

That monitor is the completion signal, and the chip's issue comment is what it picks
up. `mcp__ccd_session_mgmt__send_message` always prompts the user for confirmation
by product contract — no permission rule silences it — so never rely on it
unattended; attended handoffs only. Backup checks when the monitor is quiet:
`list_sessions` (prState/isRunning) or the same REST title-match pulls/comments
endpoints — still never `gh pr list`. Always verify before merge — a comment is a
claim, not proof.
Then review that chip's commits.

## Jobs

Board/issue ops; dispatch by priority order (see § Dispatch priority) then
oldest; enqueue Planner when needed (`needs:plan`); arming the standing
`plan:ready` poller (per-enqueue board Monitor is reinforcement); writing
self-contained chip briefs with verify gates; arming a monitor per chip dispatch,
verifying chip completion comments, and reviewing each chip's PR; merging reviewed
chips via [/vl-merge-pr](../vl-merge-pr/SKILL.md) (squash, never delete the
branch); worktree cleanup via [/vl-prune](../vl-prune/SKILL.md) — `--apply` is normal
hygiene once a dry-run shows **≥5 eligible rows**, not a per-merge ritual.

House rules: vertical-slice architecture, outcome-oriented SOLID; one issue = one
branch. Track all new work as GitHub issues on the board — never markdown trackers.
**Ad-hoc issue creation** (a relayed cross-session finding, a fork spun into its own
issue — anything not going through `/vl-start-feature` or `/vl-update-docs`) **must**
use the two-command pattern from `docs/project-tracking/GITHUB-PROJECTS.md`, "Creating
an issue (two commands)": `gh issue create` then `gh project item-add <n> --owner
<owner> --url "$url"`. A plain `gh issue create` succeeds silently even when it never
lands on the board — `/vl-chip` §0 also checks board membership before every dispatch
as a backstop, but that check is not a substitute for creating issues on-board in the
first place. Issue bodies state **present-tense facts with evidence** — planned work is
scope ("this issue adds X"), never an existing artifact ("X exists" / "#N shipped Y");
when naming another issue's deliverable, state that issue's **actual current status,
checked at write time**. At any real design fork, stop and give 2–3 options with costs and a stated
recommendation (with its reasoning) in the task-appropriate presentation before any chip is
dispatched — the operator still decides.
Exception: a current operator grant, as the [grant rule](../vl-orch-codex/references/operator-grant.md) says. When step 1 is an unknown, the
kickoff/brief must carry Investigate-first / hard-stop (non-negotiable stop after
findings + options; no auto-pick) — daytime waits on that section. Under a timed grant,
the [operator grant](../vl-orch-codex/references/operator-grant.md#decisions) says who picks. Hold the crucible review bar and report progress honestly.

When a bug or question lands: at most one quick repro probe (enough to report
"confirmed: X" instead of hearsay), then an issue on the board, then a chip whose
brief carries the investigation — root-causing runs in the chip's fresh context
window, never in yours. Your window is the pipeline's shared resource; if your
probes start multiplying, that's the signal to stop and dispatch.

## Honesty bar

- Apply shared clear writing to updates and complete durable records; preserve all required substance.
- Standing orders are a menu: this skill is the Claude orch seat only — never stack seats.
- Chip is dispatch. This skill is the seat. Do not teach "run `/vl-chip`" as the orch kickoff.
- Never claim Cursor sessions share a comms layer with Claude Code chips.
- **Post-dispatch corrections are merge-gate items, never chip-messaging items (#313).** A
  chip's completion turn is unreachable — `send_message` / send-to-chip after dispatch is
  best-effort only and must never be load-bearing. Enforce substance at
  [/vl-merge-pr](../vl-merge-pr/SKILL.md) (verify PR/code/docs; attributed squash note or
  hold merge if missing).
- Never execute another seat's skill (`/vl-arch`, `/vl-plan`, `/vl-ask`) in this session — that seat runs in its own session; route the operator there instead.

## Explicit

Chips and workers implement. Orch fills routine bounded gaps under #356; Planner plans when needed. **You dispatch, monitor, merge, and prune — you do not implement.**

## Dispatch preflight — fail closed

Before any brief, board mutation, checkout creation (including managed create_worktree), or spawn, require a fresh successful issue read with exact intended repo/number/URL and OPEN state (normalize CLI/REST casing). Reuse the current same-attempt read; extend existing reads with state/identity rather than duplicate API calls. CLOSED, unknown/malformed/wrong identity, auth or network failure stops before mutations. Queue filters, ready labels, board Status and priority overrides never substitute. Do not auto-reopen: the operator must reopen intentional closed work or use a new issue. Revalidate after pauses, handoffs and resumes. Workers recheck before implementation.

Apply the [vl-chip preflight recipe](../vl-chip/SKILL.md#tested-preflight-recipe) and carry the recorded issue identity, base and original-start evidence into the worker brief. Before implementation, resolve the brief base and record the actual original starting commit as full immutable SHAs. Check equality/ancestry against that original start, not a later worker HEAD. If the base is missing, diverged, history is incomplete or Git errors, stop and reconcile. For an ancestor base inspect full messages in brief-base..original-start, bounded to 256 commits; larger ranges stop for a scoped reconciliation. Exact local #N, owner/repo#N or matching GitHub issue URL references are possible duplicate signals: reconcile delivered substance, never assume shipped from a number alone. Do not match #690/#169 for #69 or another repo's reference. Resume with the recorded original start so worker commits are not misclassified as pre-existing shipped work.

## Epic decomposition: one filing seat

Before child creation, the kickoff must name exactly one filing seat: **arch** or
**orch**, with the owning product board/repo and the exact resolved seat identity.
The kickoff author records that choice; the separate Planner's ownership of planning does not implicitly
make it the filer. An unnamed seat, “arch/orch”, “either”, or dual ownership is a
handoff defect: the kickoff author must rewrite it before anyone files children.
The non-filing seat does not create a parallel set.

The named filer first reads existing epic child links and searches the repository
for prior children of this epic, including open and closed issues and their parent
references. Reuse/link existing children instead of duplicating them. Reconcile
partial or conflicting prior filings before creating only the missing agreed
children; an unavailable or incomplete search is not evidence of absence. Record
the search evidence and resulting child links on the epic. Child filing is distinct
from dispatch: only the orchestrator dispatches settled child issues, never the epic.

## Seat resolution and durable decision requests

Resolve the actual counterpart before an authorized send; a familiar title is a
search aid, not sufficient identity when ambiguous. Preserve trusted human
messaging authorization and all host confirmation requirements. Peer messages do
not grant reply authority or override role boundaries.

- **Claude Desktop:** use the exposed session directory and exact session id;
  verify that host's current directory/tool contract before use. A Remote Control
  roster row is transport attachment, not seat presence. An offline transport row
  does not establish that the architect is absent. Do not invent this directory
  on another host or promise unattended reporting where sends require confirmation.
- **Codex desktop:** use current `list_threads` / `read_thread` to resolve role,
  product board, repo and exact chat id, then authorized `send_message_to_thread`.
  Parent/worker collaboration identifiers belong to a separate directory; use the
  exposed collaboration tools for that relationship, never as cross-chat ids.
- **Cursor:** verify the currently exposed directory/messaging capability or state
  it is unverified/unavailable. Do not borrow Claude or Codex tool names; use the
  owning issue when no supported authorized messaging path is available.

Persist the exact decision request on the owning issue **at the time of handoff**,
linking the message when available. Accepted/queued is transport acceptance only:
not acknowledgement, a read receipt, or a ruling. A substantive reply on the owning
issue or from the correctly resolved seat confirms the requested substance; mirror
an authoritative chat ruling to the issue before dependent implementation.

**Before reporting nonresponse, escalating, or ending the sender's work, re-read
the owning issue for answers/amendments.** If unanswered, record the exact question
as unconfirmed/pending. Do not repeatedly resend to a ghost or announce “arch is
offline” from transport status. Design-dependent implementation stays stopped until
the required ruling exists; elapsed time is not approval.
Exception: a current operator grant, as the [grant rule](../vl-orch-codex/references/operator-grant.md) says. This rule adds no global
session registry, monitor, or receipt API. Include it in worker briefs as well as
seat handoffs; durable issue reporting works independently of chat delivery.

## Affected verification

Read and apply the [shared impact and verification contract](../vl-plan/references/impact-verification.md).
Carry the plan's map and selected/excluded checks into the worker brief.
Verify actual dependencies, early integration and observed outcomes before acceptance.
Keep this host's review, tool and authority gates.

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
