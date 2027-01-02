---
name: vl-cursor-handoff
description: >-
  Cursor Worker A seat — invoke only after the worker window is already rooted at
  the issue worktree. Reads the issue kickoff, builds in the owning slice, runs
  crucible → /vl-finish-feature. Does not seat the orchestrator, open folders, or
  teach a three-step paste ritual. Name is /vl-cursor-handoff — not /chip-cursor.
  Pairs with /vl-start-feature, /vl-finish-feature, /vl-prune; Claude Code chips use /vl-chip
  instead.
codex-support: "other-host-only"
codex-notes: "Cursor Worker A only; Codex workers use their self-contained vl-chip brief."
codex-invocation: "Not applicable in Codex; use the assigned Codex worker brief."
codex-prerequisites: "Cursor worker already rooted in its assigned worktree."
---

# Cursor handoff (Worker A)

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


## One-time seat reminder

At first seating or explicit reseating on this skill's applicable host, read and apply the full [seat reminder contract](../vl-orch-codex/references/seat-entry.md). Give one short reminder naming host, active seat, correct invocation, approved model/effort where known, and accurate manual setup. Preserve scoped overrides and exact active/resumed worker pins; do not repeat per turn or change the parent chat. Unknown settings stay explicit. This does not activate another seat or bypass the host boundary below.

## Codex boundary — stop here

Cursor Worker A only; Codex workers use their self-contained vl-chip brief.
Do not execute the procedure below in Codex. Not applicable in Codex; use the assigned Codex worker brief.
The remaining instructions apply only to the existing supported host.

> **Invoke only after** this window is already rooted at
> `%USERPROFILE%\.cursor\worktrees\<repo>\<issue#>-<slug>`.
> If you are still in the main clone, **stop** and open the worktree first
> (File → Open Folder / `cursor <path>`). Opening the folder is a human step —
> not this skill.

> Companion: [/vl-start-feature](../vl-start-feature/SKILL.md) already ran in the
> orchestrator session (issue, board Status, worktree, branch, kickoff). This
> skill is the **worker seat** that executes that brief. Close with
> [/vl-finish-feature](../vl-finish-feature/SKILL.md). [/vl-prune](../vl-prune/SKILL.md) is
> orchestrator-owned from the main clone. Claude Code chips use
> [/vl-chip](../vl-chip/SKILL.md) + `spawn_task`. Repo / owner / project / labels /
> stack / crucible / test command come from
> `docs/project-tracking/GITHUB-PROJECTS.md`.

## Why this exists

This Worker A flow uses the Projects board, issues and PRs as its durable
coordination channel. Cross-session messaging availability is host-dependent and
unverified here; do not infer that Cursor can never message between seats. The orchestrator leaves a self-contained
kickoff on the issue; you run this skill **in the worktree** to execute it. There
is **no auto-handoff**. Seating the orchestrator and arming monitors belong on the
**orchestrator** skill/card — not here.

## Dispatch preflight — fail closed

Before any brief, board mutation, checkout creation (including managed create_worktree), or spawn, require a fresh successful issue read with exact intended repo/number/URL and OPEN state (normalize CLI/REST casing). Reuse the current same-attempt read; extend existing reads with state/identity rather than duplicate API calls. CLOSED, unknown/malformed/wrong identity, auth or network failure stops before mutations. Queue filters, ready labels, board Status and priority overrides never substitute. Do not auto-reopen: the operator must reopen intentional closed work or use a new issue. Revalidate after pauses, handoffs and resumes. Workers recheck before implementation.

Apply the [vl-chip preflight recipe](../vl-chip/SKILL.md#tested-preflight-recipe) and carry the recorded issue identity, base and original-start evidence into the worker brief. Before implementation, resolve the brief base and record the actual original starting commit as full immutable SHAs. Check equality/ancestry against that original start, not a later worker HEAD. If the base is missing, diverged, history is incomplete or Git errors, stop and reconcile. For an ancestor base inspect full messages in brief-base..original-start, bounded to 256 commits; larger ranges stop for a scoped reconciliation. Exact local #N, owner/repo#N or matching GitHub issue URL references are possible duplicate signals: reconcile delivered substance, never assume shipped from a number alone. Do not match #690/#169 for #69 or another repo's reference. Resume with the recorded original start so worker commits are not misclassified as pre-existing shipped work.

## 0. Preconditions

- **Already in the worktree** (see the first line). Wrong root → stop; do not
  invent a second setup.
- There **must be a tracking issue** with an orchestrator kickoff.
  [/vl-start-feature](../vl-start-feature/SKILL.md) **already ran** — **do not re-run
  it**. Re-running doubles the worktree/branch.
- This skill **is** Worker A (orchestrator did setup). **Worker B** is a different
  standing-order card for solo / no-orchestrator days — **A and B are mutually
  exclusive** per issue. Never follow the B path from this skill.
- Visible worker title is `<repo-short>-<issue#>-<short-task>` where supported; preserve explicit human preferences and verify readback or give exact manual fallback. Worktree folder remains `<issue#>-<slug>`.
- Read owner / repo / default branch / stack / crucible / test command from
  `docs/project-tracking/GITHUB-PROJECTS.md` (or `gh repo view`).

## 1. Read the brief

Derive `#<N>` from the worktree branch (`feat|fix|docs/<issue#>-slug`) if needed.
Then:

1. `gh issue view <N>` — body, labels, comments.
2. Treat the **orchestrator / Planner kickoff comment** as the full brief. No
   other session shares context with you.
3. If the issue carries `plan:ready`, that kickoff + verify plan are authoritative
   — **do not re-plan**.

## 2. Build (Worker A contract)

You're the implementer for issue `#<N>`, working **only** in this worktree.

- Build in the owning vertical slice named in the kickoff. Report progress on the
  issue/PR — the orchestrator only sees the board.
- When you add or change a file under `.github/workflows/`, apply the [CI runner rule](../vl-handoff/references/ci-runners.md).
- At a real design fork: stop, comment 2–3 options with costs + your recommendation
  on the issue, and wait for the operator,
  or a ruling that is recorded under a current [grant](../vl-orch-codex/references/operator-grant.md).
- At a real design fork, also add `needs:decision` to the issue. Do not move Status; the orchestrator moves it, as [Forks and Blocked](../vl-orch-codex/references/board-intake.md#forks-and-blocked) says.
- Apply the [worker rule of the operator question rules](../vl-handoff/references/operator-questions.md#worker-rule) to each worker question.
- If the kickoff marks **Investigate-first / hard-stop**: investigate, post
  findings + options on the issue, **hard stop** — do not implement and do not
  auto-pick because findings look obvious — until the operator records the pick
  on the issue or relays it here, or a ruling that is recorded under a current [grant](../vl-orch-codex/references/operator-grant.md)
  is on the issue. A worker does not check the grant. It accepts a ruling on the issue that links the grant issue, as the grant rule requires of each decision.
- If this worktree's **direct measurement** contradicts a brief-supplied prior
  finding (certificate, exclusion list, baseline, "known" constraint): **STOP**,
  comment the conflict on the issue, and wait — never silently comply, even when
  the brief called that finding "binding". Context order:
  `direct measurement > dated ruling > record prose > recency/salience`
  ([/vl-chip](../vl-chip/SKILL.md) §2c).
- **Relayed constants / directives** ([/vl-chip](../vl-chip/SKILL.md) §2d): load-bearing
  constants from relay stay approximations until operator-direct or measured confirmation;
  a hedge marks a non-constant. Relayed directives: comply-then-verify when safe/cheap;
  verify-before-comply when destructive or risk-expanding. Record the evidence channel
  (`operator-direct` · `measured` · `relayed via <session>`).

## 3. Gates → close

1. Run the skill that the **Crucible variant** row of the Repo config names. If the row is blank or names no installed skill, stop and report it.
   A PR opens and merges at `Ready`, as the [result table](../vl-handoff/references/code-structure.md#results) says.
   This gate is not optional. The run in `/vl-finish-feature` step 5, after the rebase, is the required run.
2. **Immediately before opening the PR**, re-read the owning issue for rulings or
   amendments posted after your dispatch, and fold them in (#313) — a chip's
   completion turn is unreachable by messaging; that re-read is the reliable
   delivery channel ([/vl-finish-feature](../vl-finish-feature/SKILL.md) §6).
3. Close with [/vl-finish-feature](../vl-finish-feature/SKILL.md) — PR titled
   `#<N> …` with the merge routing from the verify plan (`Closes #<N>` or
   `Refs #<N>`). Finish-feature **reads the created PR body back** and asserts
   the keyword — fail loudly if absent; do not report success without that
   assert.
4. Right after the PR opens (or when stopping at a fork/blocker), post a concise
   completion comment on the issue leading with PR #, the close keyword
   **observed** in the created PR body (not the template), and gate results.
5. **Never merge. Never push the default branch. Never spawn sessions.**

## Honesty bar

- Do **not** claim auto-handoff, native chained slash commands, or a working
  Cursor employee command until a separate spike lands.
- Never soften A/B exclusivity.
- Never re-teach orchestrator seating, folder-open, or "paste Worker A" from this
  skill — those live on the orchestrator path / prompt cards. The Worker A card
  may remain as a paste fallback until epic retirement; **this skill is the
  invoke source of truth**.
- Never invent a second ritual name (`/chip-cursor`).

## Handoff milestone

At a completed worker unit choose continue, built-in Compact, or recommend fresh chat.
For fresh chat, save and link [`vl-handoff`](../vl-handoff/SKILL.md) first.

## Proportional TEST verification

Read and apply the [proportional TEST proof contract](../vl-plan/references/impact-verification.md#proportional-test-proof-384).
Keep the declared outcome, scoped consent, smallest action/readback and actual restrictions in the existing issue plan.
Extra infrastructure needs a concrete requirement or applicable threat; preserve host planning/review gates and honest outcome limits.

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
