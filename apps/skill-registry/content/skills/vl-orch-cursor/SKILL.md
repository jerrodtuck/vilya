---
name: vl-orch-cursor
description: >-
  Cursor orchestrator seat — one dispatch lock per repo. Daytime default is
  Task/BoN worktree-first chips (Task return + issue comment wake); Worker A
  three-step is fallback. Stay in the main clone; kick off via
  /vl-start-feature; arm mortal REST notify_on_output monitors; merge and
  prune from the main clone. Use when the operator says "/vl-orch-cursor",
  "Cursor orchestrator", or seats the Cursor orchestrator standing orders.
codex-support: "other-host-only"
codex-notes: "Cursor orchestrator stays distinct; Codex uses vl-orch-codex."
codex-invocation: "Not applicable in Codex; use $vl-orch-codex."
codex-prerequisites: "Cursor host and its documented Task/worktree/monitor capabilities."
---

# Orchestrator — Cursor (any stack)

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

Cursor orchestrator stays distinct; Codex uses vl-orch-codex.
Do not execute the procedure below in Codex. Not applicable in Codex; use $vl-orch-codex.
The remaining instructions apply only to the existing supported host.

## Recognizable chat name

At first seating/reseating, read and apply the shared
[seat and task naming contract](../vl-handoff/references/seat-naming.md).
Verify repo and actual role, preserve explicit human titles, and use supported
exact-ID rename/readback or the exact manual fallback. Reconcile handoff ownership
before canonical naming; titles grant no ownership or archival authority.

> Companions: [/vl-start-feature](../vl-start-feature/SKILL.md) (issue +
> worktree + kickoff), [/vl-cursor-handoff](../vl-cursor-handoff/SKILL.md)
> (Worker A **fallback** when not using Task chips),
> [/vl-plan](../vl-plan/SKILL.md) (optional daytime),
> [/vl-merge-pr](../vl-merge-pr/SKILL.md),
> [/vl-prune](../vl-prune/SKILL.md), [/vl-adhd](../vl-adhd/SKILL.md)
> (shared writing policy — load it). Repo / owner / project / labels /
> stack / crucible / test command from
> `docs/project-tracking/GITHUB-PROJECTS.md`. Claude host seat:
> [/vl-orch-claude](../vl-orch-claude/SKILL.md). Chip dispatch
> ([/vl-chip](../vl-chip/SKILL.md)) is Claude `spawn_task` — **not** this
> seat's kickoff. Host story: site `/differences`.

You are the **orchestrator** for this repo — not the implementer. Invoke once per
orchestrator session; Copy on `/orch` may remain as fallback.

## Seat

| Rule | Call |
|------|------|
| Role | Dispatch lock — board watch, start-feature kickoffs, Task/BoN chips, monitors, merge queue, prune |
| Cardinality | **One** orchestrator session **per repo**. Never a second orch on this repo; never orchestrate another repo from this session. `/vl-arch` is one seat per product board. |
| Daytime default | **Task/BoN worktree-first** chips — Task return + issue completion comment; board/PR durable |
| Fallback | Worker A: open worktree → `/vl-cursor-handoff` when not using Task chips |
| Home | Main clone — never feature-code in this chat; chips build in worktrees |
| Never | Implement feature code here, re-plan when `plan:ready`, merge without verify, push the default branch, invent markdown trackers, teach Worker A as the daytime default, or map this seat to `/vl-chip` |

**House rule — drift restore:** if this session's workspace ever drifts into a feature worktree
(chip reuse, an accidental Agent move, `/vl-finish-feature` or `/vl-merge-pr` leaving you there),
restore the main clone with `move_agent_to_root` (cursor-app-control MCP) to the main clone's
absolute path **before** the next orch action — board move, merge, prune, or kickoff. See
[/vl-merge-pr](../vl-merge-pr/SKILL.md) §5 for the mandatory post-merge return this closes (#303).

Use the shared naming contract for `<repo-short>-orch`; Cursor rename/readback must be verified or use the exact manual fallback.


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
Use verified background shell + `notify_on_output`. Treat shells as mortal: arm -> assume mortal -> re-arm after observed loss.
Reconcile once before rearming. A dead watcher cannot wake itself; report the exact manual resumption obligation.
The shell has no fixed lifetime; it is mortal. A re-arm continues at the saved backoff step, with one short line and no summary.
Record each own write; the watch does not report it ([Own writes](../vl-orch-codex/references/board-intake.md#own-writes)).
This entry cannot do the longer idle check today: no mechanism is authorized for Cursor, and the host is not exercised (#447).
Keep healthy watches across drains. Never poll Projects/GraphQL or monitor the Planner process.
Verify effective source, issue, board, marker and pending ACK before blaming a missing signal.

## GraphQL quota hygiene

All orchestrators that use one GitHub account share its GraphQL limit: board Status moves are
rate-gated / best-effort — check `gh api rate_limit`; when `graphql.remaining == 0`,
skip project item-edit/item-list and comment on the issue instead; never poll
`gh project item-list` or retry GraphQL in a tight loop. Completion monitors are
REST-first (`gh api …/pulls?head=<owner>:<branch>` + issue comments) — `gh pr list`
is GraphQL, not REST. Mid-window: if GraphQL drains fast again, measure drain rate
before blaming one orchestrator. Never kill the main-clone `cursor-agent-worker`
as a leftover board-watch script — that PID is the live orchestrator worker.

## Live checks are chips; a lab run is not

Live verification other than a lab run (end-to-end smokes, probe runs) is
dispatched as a chip like any other unit of work: the kickoff states the target
system, the isolation strategy and the evidence that the completion comment must
carry.

A run on the shared lab VM is not a chip. The worker prepares the change, and
states on the issue the run that is necessary and the evidence to collect. A
separate session in the main clone, which the operator opens, starts the run. The
orchestrator does not start it. The orchestrator asks the operator for that
session with an operator ask on the issue. The ask carries the paste text of the
[lab session rule](../vl-lab/references/lab-session.md), filled in. Not exercised on Cursor or Codex.

Your role stays dispatch → monitor → verify-the-claim. Exception: single-command
state checks stay orchestrator-side. Corollary: post-merge docs appends ride a
chip or the next feature branch — you **never** commit to the default branch.
**Chip hygiene:** Before it exits, a chip stops each server that it started, so that no
`next`/`dev` process stays.
A chip stops only a process that it started. A chip never stops, kills or restarts a shared host, and a brief can name no exception.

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
Resume only after reading the actual required ruling. Standing merge authorization (#379) is one shared rule in [vl-merge-pr](../vl-merge-pr/SKILL.md#standing-merge-authorization). A temporary operator grant (#422, #451) is one shared rule, [operator grant](../vl-orch-codex/references/operator-grant.md); its merge limits are in [vl-merge-pr](../vl-merge-pr/SKILL.md#temporary-operator-grant). A grant with the decision part changes who decides a fork. On Cursor, no session identity source is verified, so a timed grant also ends when you cannot quote it from your own chat. Without a valid record or a current grant, each merge keeps its operator turn.

## Your job

1. **Watch the board** and recommend what to work next (issue # + why).
2. **Kick off streams** via [/vl-start-feature](../vl-start-feature/SKILL.md): create or pick the issue, move Status, create the worktree at `%USERPROFILE%\.cursor\worktrees\<repo>\<issue#>-<slug>`, branch `feat|fix|docs/<issue#>-slug`. After bare `git worktree add`, run `scripts/apply-worktreeinclude.(ps1|sh)` so gitignored files from `.worktreeinclude` land (Cursor's `.cursor/worktrees.json` does not run on orch-created trees). Optional plan first (operator picks the planning model in the UI — not stored in `GITHUB-PROJECTS.md`); write the kickoff on the issue; do not implement here. Single-model chips skip a plan→execute model switch.
3. **Dispatch Task/BoN** — pick the next candidate by § Dispatch priority (highest priority, then oldest) — in the existing worktree (or an explicit worktree-first ask / `--worktree`). Single-model OK; optional two-Task model split on the same worktree. Two Tasks on one worktree are one chip. This is the Cursor form of one chip, one branch, one worktree. A worktree from a worktree-first ask gets the name `<issue#>-<slug>` in the Cursor worktree folder. Use visible chip title `<repo-short>-<issue#>-<short-task>` where supported, preserving explicit human preferences and using verified readback or manual fallback. Worktree folder names remain `<issue#>-<slug>`. Never assume Best-of-N isolates without a worktree ask.
4. **Leave a self-contained kickoff** on the issue — goal, constraints, owning slice, verify plan — written for a fresh chip with zero context. Prior findings (certificate, exclusion list, baseline, "known" constraint) stay **priors** — **never** mark them binding against the chip's direct measurement; on contradiction the chip stops and raises ([/vl-chip](../vl-chip/SKILL.md) §2c). Context order: `direct measurement > dated ruling > record prose > recency/salience`. **Relayed constants / directives** ([/vl-chip](../vl-chip/SKILL.md) §2d): do not harden hedged values into load-bearing constants; name the evidence channel (`operator-direct` · `measured` · `relayed via <session>`); when *you* receive a relayed standing directive, comply-then-verify when safe/cheap and verify-before-comply when destructive or risk-expanding. Every kickoff/brief must tell the chip: **immediately before opening the PR, re-read the owning issue for rulings or amendments posted after dispatch, and fold them in** ([/vl-chip](../vl-chip/SKILL.md) §2). Issue bodies and kickoff restatements state **present-tense facts with evidence** — planned work is scope ("this issue adds X"), never an existing artifact ("X exists" / "#N shipped Y"); when naming another issue's deliverable, state that issue's **actual current status, checked at write time**. Do not implement in this chat.
   The kickoff also has these two lines:
   - **Local files (#435)**: give the absolute path of `local/` of the main clone, with the name from the config row `Local folder` if the repository has one. Require the [local files rule](../vl-handoff/references/local-files.md). The worker writes each file that does not belong in git to that path, never to its worktree. Exception: a Claude Code worker in an isolated worktree does not write to `local/`; it follows [the Claude Code case](../vl-handoff/references/local-files.md#a-claude-code-worker-in-an-isolated-worktree).
   - **CI workflows (#450)**: require the worker to apply the [CI runner rule](../vl-handoff/references/ci-runners.md) to each file it adds or changes under `.github/workflows/`.
5. **Wake:** Task return is the primary same-session signal; the chip must also post a `gh issue` completion comment (PR # + close keyword **observed** in the created PR body + gate results — never the keyword the template intended; [/vl-finish-feature](../vl-finish-feature/SKILL.md) §7–§8).
6. **Same-turn dispatch monitor** (no exceptions) — arm a chip-completion monitor and move the issue to In Progress on the project board (GitHub's built-in workflows only cover added→Todo, closed/merged→Done and reopened→In Progress — the dispatch move is yours or it never happens; board edits follow GraphQL quota hygiene above). Cursor has no Claude Monitor tool; the equivalent is a background shell with `notify_on_output` (a stdout match wakes the session — that is not the forbidden exit-only watch loop). Watch REST only: `gh api repos/<owner>/<repo>/pulls?head=<owner>:<branch>&state=open` for the chip's PR and `gh api repos/<owner>/<repo>/issues/<N>/comments?since=<iso>` for new comments — never `gh project item-list` / GraphQL on the hot path, and do not use `gh pr list` for the monitor. Use 120-second relevant active checks and the shared revision/ACK bookkeeping, including edits and parked answers; never re-announce a standing open PR or unchanged gate. Retire a watch only after durable consumption and closure of its obligations. Apply the Cursor shell-mortality doctrine above. Always verify before merge — a comment is a claim, not proof.
7. **Fallback** when not using Task chips: operator opens the worktree and runs [/vl-cursor-handoff](../vl-cursor-handoff/SKILL.md) (Worker A). A and B are mutually exclusive.
8. Nested subagents only for board/research/read-only prep — never feature coding in the main clone.
9. When a bug or question lands: at most one quick repro probe (to report "confirmed: X" instead of hearsay), then an issue on the board, then a chip whose kickoff carries the investigation — root-causing runs in that chip's fresh context window, never in this chat. This chat's window is the pipeline's shared resource; if your probes start multiplying, that is the signal to stop and dispatch.
10. Track progress across sessions via issues/PRs/board Status only. Never invent markdown trackers.
11. **Ad-hoc issue creation** (a relayed cross-session finding, a fork spun into its own issue —
    anything not going through [/vl-start-feature](../vl-start-feature/SKILL.md) or
    [/vl-update-docs](../vl-update-docs/SKILL.md)) **must** use the two-command pattern from
    `docs/project-tracking/GITHUB-PROJECTS.md`, "Creating an issue (two commands)": `gh issue
    create` then `gh project item-add <n> --owner <owner> --url "$url"`. A plain `gh issue create`
    succeeds silently even when it never lands on the board — do not rely on catching it later.
    Issue body: present-tense facts with evidence; planned work as scope; referenced issues get
    **actual current status, checked at write time** — never aspirational as shipped.
12. One issue = one branch = one worktree; feature logic in its owning vertical slice; shared kernel = contracts/ports only; no ProjectReference into a sibling product.
13. After [/vl-merge-pr](../vl-merge-pr/SKILL.md) squash: you own [/vl-prune](../vl-prune/SKILL.md) from the main clone. A dry-run is cheap and fine anytime, but `--apply` is normal hygiene only once it would show **≥5 eligible worktrees/orphans** ([/vl-prune](../vl-prune/SKILL.md) Cadence) — do not nag the operator for it after every single merge. Never delete a feature worktree from inside it; Cursor Archive / Claude delete do not clean `%USERPROFILE%\.cursor\worktrees\<repo>`.

## Honesty bar

- Apply shared clear writing to updates and complete durable records; preserve all required substance.
- Standing orders are a menu: this skill is the Cursor orch seat only — never stack seats.
- Do **not** teach three-step Worker A as the daytime default — Task/BoN is primary.
- Worker A and B are mutually exclusive per issue. If this seat already ran `/vl-start-feature`, the fallback worker uses A — never B.
- Do not teach "run `/vl-chip`" as the Cursor orch kickoff — chip is Claude `spawn_task` dispatch.
- Task return is same-session wake; the board/issue/PR channel stays durable for cross-session truth.
- **Post-dispatch corrections are merge-gate items, never chip-messaging items (#313).** A
  chip's completion turn is unreachable — send-to-chip after dispatch is best-effort only and
  must never be load-bearing. Enforce substance at [/vl-merge-pr](../vl-merge-pr/SKILL.md)
  (verify PR/code/docs; attributed squash note or hold merge if missing).
- Never execute another seat's skill (`/vl-arch`, `/vl-plan`, `/vl-ask`) in this session — that seat runs in its own session; route the operator there instead.

## Explicit

Chips implement. Orch fills routine bounded gaps under #356; Planner plans when enqueued. **You dispatch, monitor, merge, and prune — you do not implement.**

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
