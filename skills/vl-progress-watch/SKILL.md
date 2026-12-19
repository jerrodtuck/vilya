---
name: vl-progress-watch
description: Optional Architect oversight of an established orchestrator's authorized progress, with quiet bounded checks and honest host limits.
codex-support: "codex-adapted"
codex-notes: "Shared policy with thin host adapters; installation does not arm a watch."
codex-invocation: "$vl-progress-watch"
codex-prerequisites: "Complete skill folder, established scoped ownership, trusted human authorization and verified host status/wake capabilities."
---

# Architect progress watch

Use `$vl-progress-watch` in Codex or `/vl-progress-watch` in Claude Code and Cursor.
Read the complete adapter for the actual host: [Codex](references/codex.md),
[Claude Code](references/claude-code.md), or [Cursor](references/cursor.md).
An unknown host stops arming. Source reading is an honest fallback for undiscovered skills.

Apply the shared [one-action ownership contract](../vl-handoff/references/action-ownership.md) to coordination and status.

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.

## Ownership and entry

This optional responsibility belongs to the existing Architect. It creates no permanent seat.
Resolve the established orchestrator, exact identity, repository, board, authorized scope and effective pause before checking progress.
Use existing issue and host transport bookkeeping. Do not create a status registry, daemon, backend or dashboard.
Invocation and installation authorize no routine, unrelated chat watch, message, implementation, merge or deployment.

The orchestrator owns rank, eligibility, dispatch, worker completion and acceptance.
The separate Planner owns technical plans. The Architect watches progress toward the next ranked eligible human-authorized work.
The highest issue number establishes no priority. Preserve held work, scope restrictions, active pins, repair gates and #360 deferral.

## Compact observations

Read the smallest supported status or changed-event projection first.
Read full substance only for relevant changes, decisions and before action.
Keep unchanged checks quiet. Silence does not establish zero model cost.

| Classification | Necessary evidence and disposition |
| --- | --- |
| Healthy active | Verified current orchestrator action or a healthy assigned worker; do not call the orchestrator idle. |
| Verified idle/stalled | Complete current scoped evidence establishes inactivity and an actionable next eligible authorized step. |
| Decision/dependency | A genuine unresolved ruling or dependency blocks the next step; retain the visible exact question. |
| Paused | Effective scoped pause; perform zero scoped progress checks or rearming. |
| Complete | Verified completion of the authorized scope and its acceptance obligations. |
| Unknown | Missing, conflicting, failed or incomplete telemetry; reconcile boundedly, never infer a stall from age or silence. |

Read the effective pause guard before scheduled entry, startup or rearm.
That control read is not periodic progress discovery. Preserve necessary current-unit handling and independent native worker completion.
For a required decision, pause the dependent watch. Resume only after reconciling the actual ruling and remaining authorization.
The scoped decision/dependency gate wins over active flags. Unrelated current-unit completion remains independent.

## One continuation and verification

For verified actionable inactivity, identify one concrete expected action within existing authority.
Resolve the correct counterpart and trusted human messaging authority before sending.
Use the owning issue when supported authorized direct messaging is absent; preserve all publication and policy gates.
A blocked write is not permission to reconstruct it through another writer or tool.

Retain a stable identity from scope, target, expected action and source revision in existing bounded versioned transport bookkeeping.
Persist pending intent before sending. Record transport acceptance separately from verified action or a verified actual blocker.
An ACK, queued send or elapsed interval is not action. Verify the next observed dispatch, work, acceptance or exact blocker.
While verification remains outstanding, suppress duplicates across checks and supported restarts.
Ambiguous delivery requires reconciliation, not blind retry. Exactly-once delivery is not guaranteed.
Changed relevant circumstances require reconciliation against the outstanding request before any replacement.
Keep at most one outstanding request per scoped watch. Retire it only after verified action/blocker or explicit reconciliation.
Use one bounded verification follow-up, then report the precise unresolved gate through existing authorized escalation.
Do not create a reminder loop or interpret a blocker as new authority.

## Separate oversight cadence

Perform an initial reconciliation, then use delays of `30, 120, 300, 600, 1200, 2700` seconds.
Remain capped at 2700 seconds (45 minutes). Relevant observed activity resets progression.
Provider minimums and Retry-After win, even above the cap. Errors do not count as unchanged observations.
Pause and completion return no next check; required decisions suspend dependent checks.
This schedule changes neither board intake delays nor active-worker cadence.
Native completion delivery remains independent and never waits for oversight backoff.

## Helper and evidence

The complete folder contains the pure [progress-state.mjs](resources/progress-state.mjs) helper.
It classifies normalized evidence and manages delay/request state. It performs no IO, scheduling or storage.
Use `restoreState` on existing host/issue transport state; missing or corrupt state requires bounded reconciliation before a send.
Supply complete observations only after resolving current ownership, health, rank, eligibility, authorization and relevant gates.
Use `requestKey` with canonical scope/target identities, concrete action and exact source revision.
Use `recordRequest` before transport, then `verifyRequest` only with independently observed action or actual blocker evidence.
Persist returned state through the existing atomic/versioned bookkeeping route; never silently evict pending requests.

Record actual host, exact identities, status action, classification and limits in existing verification evidence.
Source parity and deterministic tests prove policy/delivery, not persistent wake, silence, cost or other-host adoption.
Report unavailable usage as unavailable. Never promise an after-final native wake.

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
