# Board intake and adaptive watches (#384)

Read this contract with the applicable host adapter before intake or parked-watch changes.
This contract covers #379 requests 1 and 2 once. Request 3, standing merge authorization, is one shared rule in [vl-merge-pr](../../vl-merge-pr/SKILL.md#standing-merge-authorization). A temporary operator grant (#422) is a second shared rule, [operator grant](operator-grant.md). [vl-merge-pr](../../vl-merge-pr/SKILL.md#temporary-operator-grant) holds only its merge limits.
The owning issue holds direction, questions, rulings, plans and evidence. Local state holds transport bookkeeping only.

## Publish and consume a handoff

Before handoff, verify the exact repository, OPEN issue, configured board membership and effective installed source.
Use the current fresh identity/board read. Do not add Projects polling to the hot path.
Put `<!-- vilya-handoff:v1 mode=dispatch -->` in the architect handoff comment.
Apply `handoff:pending` for discoverable intake. Create the label once if absent under authorized issue setup.
For record-only substance, use `<!-- vilya-handoff:v1 mode=record-only -->`.
Treat unmarked comments as record-only. Legacy `dispatch:` prose alone does not satisfy this board-intake marker.
`do-not-dispatch, filed-for-record` remains record-only. Never infer dispatch authority from a pending label alone.
For amendments, edit the source comment or add another marked comment. Reapply `handoff:pending` when consumption is needed.
`plan:ready` still means a finished plan. A pending handoff requests ranked triage, not implementation or a priority override.

Read relevant changed substance before action. Preserve priority, dependencies, exact issue gates and role boundaries.
Route to Planner enqueue, an existing accepted plan, record-only, or a named pending decision.
Post a substantive acknowledgment on the issue. Name the consumed source, understood change, route and remaining gate.
Include this exact marker shape, with the source comment's REST numeric ID, exact `updated_at` and SHA-256 of its UTF-8 body:

```text
<!-- vilya-handoff-ack:v1 source=123 updated_at=2026-10-21T12:00:00Z sha256=<64-lowercase-hex> -->
```

Validate the receiver's identity and authority. The marker alone is not substantive consumption or approval.
An ACK records revision consumption and route; it does not establish the resulting lifecycle action.
For Codex receiving-turn execution, apply [Actionable intake and lifecycle](../SKILL.md#actionable-intake-and-lifecycle).
Existing human-authorized work can require reconciliation of record-only facts without granting new implementation authority.
An acknowledgment consumes only its exact revision. Transport acceptance, label removal and local emission never consume it.
Before removing `handoff:pending`, reconcile all source revisions again. Retain the label if any revision remains unconsumed.
A concurrent amendment stays pending. A stable pending question or policy gate does not create repeated fresh wakes.

## Forks and Blocked

At a worker fork:

1. The worker posts the options, their costs and a recommendation on the owning issue before it returns.
2. The worker adds `needs:decision`. The worker does not move Status.
3. The orchestrator moves Status to **Blocked** when it reads the fork.

Stop dependent work until the required ruling exists.
A Planner that stops at a fork is a seat, not a worker. It adds the label and moves Status itself, as
[Forks while planning](../../vl-plan/references/planner-contract.md#forks-while-planning) says.
Register the issue as a parked watch. Keep its question and authoritative answers on the issue.
Do not repeat the request because time elapsed. Re-read answers before escalation or ending work.

### Record a ruling

The seat that records a ruling on the issue removes `needs:decision` in the same turn, if no other fork is open on that issue.
The ruling comment has the `vilya-decision:v1` marker of the [marker table](#marker-table).
The orchestrator then moves Status out of **Blocked**.

## Marker table

A marker is an HTML comment that starts with `vilya-`. This table lists each marker that a seat writes.
A seat or a worker writes no marker that is not in this table.

| Marker | Who writes it | Meaning |
| --- | --- | --- |
| `vilya-handoff:v1 mode=dispatch` | The Architect, or a seat that hands work to the orchestrator | Requests ranked triage. |
| `vilya-handoff:v1 mode=record-only` | Each seat | A record. It requests nothing. A worker report uses it. |
| `vilya-handoff-ack:v1 source= updated_at= sha256=` | The orchestrator | The handoff is read in full. |
| `vilya-plan-kickoff issue=N`, with optional `amendment=N` | The Planner | The kickoff and verify plan, or an amendment. |
| `vilya-decision:v1 needs-decision-resolved=<key> choice=<X>` | The seat that records a ruling | The ruling for a fork. `<key>` is the comment ID of the fork, or a short name for it. |
| `vilya-operator-ask:v1` | See the [canon rule](https://github.com/jerrodtuck/vilya/blob/master/docs/project-tracking/GITHUB-PROJECTS.md#operator-questions-and-actions-needsoperator) | See the canon rule. |
| `vilya-operator-answer:v1 ask=<ID>` | See the [canon rule](https://github.com/jerrodtuck/vilya/blob/master/docs/project-tracking/GITHUB-PROJECTS.md#operator-questions-and-actions-needsoperator) | See the canon rule. |
| `vilya-grant:v1` | See the [grant rule](operator-grant.md) | See the grant rule. |

## Completion reconciliation

Apply the scoped pause guard below before discovering or selecting new queue work.
During a pause, reconcile only current authorized units and their necessary results, decisions and handoffs.
The continuation contract does not authorize taking the next unrelated backlog unit while intake is paused.

After an accepted unit or batch, the orchestrator reconciles remaining authorized scope before finalizing the turn.
Reconcile relevant active workers, the current queue and substantive issue amendments once at this boundary.
Reuse sufficient current evidence and inspect relevant changes.
If eligible authorized work remains, continue during the active turn under existing ranking, settled plans, ownership and dependencies.
A locally chosen batch boundary does not complete an open-ended authorized queue request.
An open epic or Todo status does not authorize dispatch. Preserve operator holds and all existing authority gates.

If no eligible work remains, report actual issue-by-issue dispositions and each precise remaining gate.
Distinguish delivered/unmerged, held for approval, deferred/parked, unresolved decision/dependency and epics requiring reconciliation.
Identify genuinely ready next work when present; do not manufacture implementation from an unresolved obligation.
Use commentary for next actions during work. Final reports describe performed actions and outstanding obligations.
Never finalize with an unperformed promise to reconcile, continue or check the remaining queue.
Do not rescan full issue bodies or rerun tests merely to stay active.

Active-turn continuation is not a persistent wake. A final message does not arm a watcher.
When future intake is expected, name the actual supported authorized wake and its observed status.
If authorization or capability is absent, report intake unarmed and its exact resumption obligation.
This completion check creates no automation, daemon, service, role or authority to resume parked work.

## Schedule and silent checks

Paused intake performs ZERO intake checks. It does not continue capped polling or merely mute output.
Native child completion and necessary current-unit handling remain independent of intake scheduling.

Perform one initial reconciliation. After successive unchanged reconciliations, delay `30, 120, 120, 300, 300, 600` seconds.
Continue at 600 seconds. Newly actionable revisions reset idle progression; unchanged gates do not.
Relevant active-worker or expected-handoff watches use 120 seconds. Keep unrelated idle streams separate.
Honor provider minimum cadence and Retry-After, even above 600 seconds. Failures and partial responses are not empty queues.
Document the supported fallback when the host cannot use the exact schedule.
Idle detection can take ten minutes, excluding outages and provider restrictions.

A restart of the same watch loads its saved state. The watch continues at its saved backoff step.
Only a newly actionable revision sets the step back to 30 seconds.
An expiry of the host watch tool is not a board change. An expiry or a restart does not set the step back.
A quiet restart gives one short line and no summary. A restart is quiet when the watch had no new relevant revision.
A host that can restart its watch with no turn gives no message.

### Longer idle check (#447)

A quiet expiry is an expiry of the host watch tool with no new relevant revision during its lifetime.
At each quiet expiry, call `recordExpiry` and persist its state. It returns the mode `fast` or `long`.
In the mode `fast`, restart the in-session watch.
After 4 quiet expiries in sequence, the mode is `long`. The seat then stops the in-session restart and uses the longer check.
The longer check is 60 minutes. The helper has the two values as `QUIET_EXPIRIES_BEFORE_LONG` and `LONG_CHECK_SECONDS`.
A newly actionable revision, a dispatch or an operator message sets the count to 0. The watch then returns to the fast cadence.
`reconcile` sets the count to 0 for a newly actionable revision. For a dispatch or an operator message, call `resetQuietExpiries`.
A failed check and an own write are not board changes. They do not change the count.

The longer check uses only a mechanism that the operator authorized for that seat on that host.
This policy creates no scheduled task, automation or routine, and it grants no authority to create one.
A host entry with no authorized mechanism says that it cannot do the longer check. That seat stays at the fast cadence.
The maximum wait for a handoff on an idle board is 60 minutes plus one check. A host entry can state a shorter wait.
The pause guard applies to the longer check too. Read the durable scoped pause before each start of the longer check.
A paused scope does zero checks. At a pause, stop the longer check as one of the recorded mechanisms.
The mode change is silent in the watcher layer. The seat reports the mode in one short line when it changes.

Run unchanged checks in the supported watcher/control layer. Emit no wake, model summary or user update for unchanged state.
Prefer narrow REST label/issue discovery and conditional requests. Never hot-poll Projects or GraphQL.
Paginate every response fully before advancing a watermark. Use updated timestamps with an overlapping boundary, not ID-only cursors.
`sinceBoundary` subtracts one second from the last complete watermark. Deduplicate by exact revision key.
For registered parked/active issues, check body, labels and comment updates, including edited old comments.
Use issue comment `since` by update time; preserve equal-time results and follow every pagination link.
Use complete issue listings rather than truncated search results where search limits could hide candidates.
Fetch full substance only for relevant changes and before action. Own ACKs and unrelated comments do not become actionable revisions.
The section [Own writes](#own-writes) gives the method for the seat's own actions.
Label removals, parked answers and relevant body changes need normalized revisions too; include stable source identity and hashed content.
If a changed pending gate needs no new action, reconcile it without emitting another actionable revision.

## Own writes

A seat's watch does not report that seat's own comments, label changes, closes and merges.
All seats can post with one GitHub account. Thus the author of a revision does not identify the seat.
A seat records each write that it makes on a watched issue or PR. The record is transport bookkeeping in local state.
For a comment, record its REST numeric ID, its exact `updated_at` and its body. Only that exact revision is the seat's own.
For a label change, a close or a merge, read the issue again after the write.
The new revision is the seat's own only if its content is equal to the earlier content plus the seat's change.
If the content has another difference, the revision is not the seat's own, and the watch reports it.
A change by another seat between the write and the read must not be lost.

Make this decision with `isOwnRevision({before, change, observed})` from the helper.
If a record is absent, incomplete or in doubt, the revision is not the seat's own.
Pass an own revision to `reconcile` with `own: true`. The helper consumes that exact revision and returns no wake for it.
An own revision does not set the backoff step back. It is not an acknowledgment of the handoff of another seat.
If the watch reported a revision before the seat recorded it, the later `own: true` consumes it. No second report follows.
An own revision uses one state entry until its issue retires.

## Coordinated Pause intake and Resume intake

The operator gives **Pause intake** or **Resume intake** once to the owning orchestrator.
Use this existing entry for Codex and Claude Code; no separate command skill is needed.
The orchestrator coordinates the established orchestrator, separate Planner and product Architect without taking over their role work.
One scoped human request authorizes this coordination through supported controls and transport, subject to host-required confirmations.

### Resolve and record before controls

Reuse established scope when verified. Resolve the actual repository, product board and exact three seat identities through supported host lookup.
Ask only when product or seat selection is genuinely ambiguous.
A temporary native planning delegate does not establish a permanent Planner identity.
Inventory only actual scope-owned discovery mechanisms and their exact IDs, ownership, status and relevant settings.
Record **none** for a seat without a routine; never create one to pause it.

Before changing controls, save the pause intent on the existing owning issue and read it back.
Use the durable comment identity as the stable pause identity, or retain an existing pause identity for repeated commands.
Record the source request, repo/board, exact seat IDs, mechanism IDs, prior status/settings and continuing active units.
Include each observed or pending disposition. Link subsequent results and resume evidence to this same record.
Use existing host state for schedule bookkeeping; do not create a registry, controller, daemon or scheduler.
If persistence fails, stop before control changes. Preserve unresolved or conflicting evidence for bounded reconciliation.

### Pause and guard every entry

Stop new queue intake and recurring discovery owned by the recorded scope, including runs that would produce no notification.
Prefer supported direct centralized controls when ownership and scope are exact.
Do not send cross-chat messages solely to stop a known centrally controlled schedule.
Where seat consumption is necessary, use authorized transport and require substantive consumption plus actual control readback.
Queued delivery, ACK-only messages, DONT_NOTIFY, hidden output and silence do not prove that checks stopped.

At startup, scheduled invocation and rearm, read the effective durable scoped pause before queue discovery or rearming.
A stale scheduled invocation must refuse new intake and rearm while that pause remains effective.
Missing, corrupt or conflicting pause evidence requires bounded reconciliation before new intake; never silently assume resumed state.
This guard read and necessary current-unit reconciliation are control operations, not permission for periodic queue checks.
Keep pending work and decisions discoverable on existing issues without periodic reminders.

Preserve active workers, native completion waits, result collection, verification and necessary in-flight decisions or handoffs.
Finish current authorized units, then stop before the next unrelated backlog unit.
Do not archive, delete or rename sessions, close issues, release locks, remove worktrees or cancel workers.
Keep unrelated Architect responsibilities active. Narrow a shared routine only through supported scope controls.
If the routine cannot be split safely, leave it unchanged and name the resulting partial limitation.

### Resume the same scope

Resolve the same pause identity and current ownership. Reconcile its relevant queue and amendments once before restoring intake.
Restore only mechanisms that this pause stopped and that were previously active and authorized, using their saved relevant settings.
Preserve independently paused mechanisms, decision holds, parked work, rank, deferred work and #360 deferral.
Resume grants no partial-write resumption, blocked implementation, new routine, new session or removal of protections.
Resolve conflicting current settings before writing; do not overwrite a newer independent pause.
Record actual restored readback and clear only the corresponding scoped pause.
If restoration is partial, retain unresolved per-mechanism pause obligations and report them explicitly.
Repeated pause/resume commands reuse the record and observed state without duplicate watchers or repeated setting churn.

After that one resume reconciliation, restart unchanged delays at `30, 120, 120, 300, 300, 600` seconds, capped at 600.
Only newly actionable work resets progression; unchanged gates do not.
Use silent supported watcher/control checks without unsupported model-free claims.
Errors are not empty queues. Honor provider minimum cadence and Retry-After, even above the cap.
Native child completion remains event-driven and does not wait for intake backoff.

### Consolidated result and proof

Return one result with an explicit **paused**, **resumed**, **pending** or **none** disposition for each of the three seats.
Include exact mechanism readback, continuing active work, unrelated scope retained and the precise remaining resumption action.
If a capability or required confirmation is missing, name it and the shortest single-orchestrator completion path.
Do not claim another seat changed from transport acceptance or instruction parity.

Exercise the existing orchestrator entry against safe owned state, including durable reload, stale-entry refusal and prior-state restoration.
Retain independent pauses, unrelated Architect scope and #360; verify current-unit result handling separately.
An instruction/state walkthrough proves only those boundaries. Source checks do not prove actual stopped scheduler runs.
Without an existing authorized owned routine, scheduler stop/resume acceptance remains pending; never create one for proof.
Record Codex and Claude Code observations separately. An unavailable host remains runtime UNVERIFIED.

### Cursor: pause and resume by hand

Cursor does not support the coordinated form. It has no cross-chat messaging and no central control of the shell of another chat.
This procedure is not exercised on Cursor.

1. The operator types **Pause intake** in each Cursor seat chat of the repository: orchestrator first, then Planner and Architect.
2. The orchestrator seat writes the pause record on the owning issue, as this section says for the other hosts. It writes the record before it stops a shell. The other seats read it.
3. Each seat stops its own intake shell and says which shell it stopped. A seat with no shell says "none".
4. A seat that starts or re-arms reads the pause record first. It does not arm while the pause is in effect.
5. To resume, the operator types **Resume intake** in each chat. Each seat reconciles the queue one time and arms its shell again.

## Optional Architect progress oversight

The separate [progress-watch contract](../../vl-progress-watch/SKILL.md) permits authorized Architect oversight of an established orchestrator.
It observes progress toward the next ranked eligible human-authorized work, never issue-number order.
Its 45-minute capped schedule belongs only to that scoped oversight stream.
Keep this contract's intake delays, active-worker cadence, native completion and separate Planner ownership unchanged.
Apply scoped pause to oversight too: zero scoped progress checks or rearming, with necessary current-unit handling retained.

## Pure helper and persistence boundary

The complete `vl-orch-codex` folder includes [intake-state.mjs](../resources/intake-state.mjs).
Install complete sibling folders for shared references. Raw SKILL.md downloads alone are incomplete.
The helper starts no process. It owns no REST, filesystem, timer or host wake mechanism.
Import `revisionOf`, `initialState`, `restoreState`, `reconcile`, `markEmitted`, `sinceBoundary`, `isOwnRevision`, `recordExpiry` and `resetQuietExpiries` from its absolute resolved path.
A state file without the count of quiet expiries loads with the count 0. It needs no reconciliation because of the new field.
`revisionOf({issue, source, updatedAt, content})` hashes exact content and returns stable revision metadata plus `key`.
Use a canonical issue URL and stable source identity, such as `comment:123`, `body`, `labels` or a PR identity.
The adapter supplies normalized observations:

```js
const result = reconcile(state, {
  ok: true, complete: true, watermark: lastFullyFetchedUpdate,
  revisions: [{ ...revision, mode: 'dispatch' }],
  acknowledgments: [{ key: consumedRevision.key, substantive: true }],
  active: false, minimumSeconds: 0, retryAfterSeconds: 0,
});
```

Set `mode: 'dispatch'` only after verifying the exact dispatch marker and pending label.
Defer dispatch-marked sources without the pending label, as described under Publication ordering.
Unmarked and explicit record-only revisions default to record-only.
`dispatchCandidates` permits ranked consideration only; it never authorizes dispatch.
Set `substantive: true` only after reading the valid receiver's substantive prose and exact durable ACK marker.
On failed requests or incomplete pagination, pass `ok: false` or `complete: false`.
The helper preserves cursors, revisions and empty-check progression, then returns a safe retry delay.
Use a separate state per independently scheduled stream. Do not let active watches accelerate unrelated idle intake.

Persist `result.state` through atomic replacement before bounded host output. Then persist `markEmitted(state, result.wakes)`.
Do not call `markEmitted` unless output was accepted. Emitted remains unconsumed until the durable ACK exists.
A crash between persistence and output can repeat delivery; no exactly-once claim is supported.
On restart, load the versioned state and reconcile pending labels plus registered watches against durable ACKs.
Never seed away unconsumed work. Corrupt, missing or incompatible state requires bounded reconciliation before action.
`restoreState` reports `reconcileRequired`; it does not silently establish consumption.
The helper retains at most 2048 revision entries. Capacity errors stop advancement without silently evicting pending work.
Retire entries only after durable consumption and closure of watch obligations through explicit `retiredIssues`.
Keep pending, emitted and consumed distinct. Advance watermarks only after complete observations; pending work survives watermark changes.

## Host execution and liveness

Cursor: verify REST/background-shell/`notify_on_output` capabilities before arming.
Use arm -> assume mortal -> re-arm after observed death or a missing expected signal.
Reconcile once before rearming. Keep a healthy watcher across drains; do not restart it merely to seed state.
A dead watcher cannot wake itself. Report the owning issue and exact missing wake capability for manual resumption.
Do not invent Cursor cross-chat messaging. Preserve the existing branch-based PR matching rules.
Cursor cannot do the longer idle check today: no mechanism is authorized for it, and the host is not exercised (#447).

Claude Code: use its exposed Monitor/wake contract and verified minimum cadence.
Do not import Cursor shell lifetime guarantees.
While a chip runs, a handoff is expected or the mode is `fast`, do not substitute an exit-only watch loop for the Monitor.
Preserve title-based PR matching for random Claude branches and all host confirmation requirements.

Claude Code, longer idle check: the Monitor ends after 30 minutes at most (measured 2026-12-28, #447), so it cannot do a 60-minute check.
The operator authorized one mechanism for the mode `long` only ([#447 ruling](https://github.com/jerrodtuck/vilya/issues/447#issuecomment-8135513729)).
That mechanism is a background shell (`run_in_background`) that checks in silence and then exits.
The shell continues the idle delays at the saved step. It exits at a new relevant revision, or after 60 minutes at most.
Its exit starts one turn. An exit after 60 minutes with no revision is a quiet expiry; start the shell again.
Because the shell exits at a change, the maximum wait on this host is one check interval (600 seconds at the cap) plus one check.
The shell gives one notice only, at its exit. Start it again after each exit.
Known risk: a shell that stops with no exit gives no signal, and the seat cannot wake itself.
The shell writes the time of each check to the state. The seat records the start time and the 60-minute deadline of each shell.
At each turn that another event starts, compare the present time with that deadline.
If the deadline passed with no exit notice, reconcile one time and start the watch again in the mode `fast`. Report the gap in one short line.
Until such a turn, intake is unarmed and the maximum wait does not apply.
Measured: one shell run of 37 minutes woke the session. Not measured: a run of 60 minutes or more, an app update and a closed session.

Codex: retain native child completion, active-turn waits and authorized resolved cross-chat messages.
Active-turn waits end with the turn. Recurring intake requires separate human authorization and supported automation.
Codex cannot do the longer idle check without such a separately authorized automation; none is authorized by #447, and the host is not exercised.
Do not arm an automation through installation of this policy.
If silent model-free variable cadence is unavailable, report that limit. Do not add a daemon, CLI backend or fixed model loop.

Before blaming a dead monitor, verify effective instruction source, exact issue, board membership, handoff marker and pending ACK.
Reconcile changed answers and revisions before resumption. Preserve required Planner/operator decisions and the same-defect repair ledger.
Keep API request counts, watcher wakes and model issue reads separate in evidence. Missing usage is unavailable, not zero.
A native handoff demonstrates only that path. Source checks and simulated watcher loss do not prove Cursor/Claude wake or model-free silence.

## Publication ordering

If a dispatch-marked source lacks handoff:pending, defer its handoff observation; do not normalize it as record-only.
Reconcile every pending-labeled issue's complete marked sources, independent of the stream watermark, including at startup.
A later pending label therefore exposes the original exact comment revision for ranked triage and its matching ACK.
Keep unmarked and explicit record-only substance conservative. Neither becomes a dispatch candidate through a label alone.
Parked-answer watches use their own source namespace; they never consume unpublished architect direction as a handoff.
Normalize label/body changes for parked answers as reconciliation events, not automatic dispatch instructions.
Record their substantive consumption on the issue; do not confuse them with a comment handoff ACK.
