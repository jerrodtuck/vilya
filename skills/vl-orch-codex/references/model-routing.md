# Codex routing and repair contract (#357)

Read and apply this full reference before Codex phase selection, worker implementation,
repair, independent review or resumption. It supplements the seat/checkout/quality gates
in [vl-orch-codex](../SKILL.md), never changes ownership or operator merge authority.
This operator approved the original policy on 2026-10-03 in
[#347 direction/ADR](https://github.com/jerrodtuck/vilya/issues/347#issuecomment-5975011992),
with the [settled plan](https://github.com/jerrodtuck/vilya/issues/347#issuecomment-5975070688).
Issue #357 revised the model route on 2026-10-08 using current independent
benchmark screening and a matched Vilya probe. Other operators retain configured
defaults absent their own authorization.

Issue [#380](https://github.com/jerrodtuck/vilya/issues/380) supersedes the earlier
orch-owned planning and unconditional separate-review requirements for this operator.
The separate Planner owns plans. The orch consumes them and verifies acceptance.
Historical ADRs and fixed evaluation protocols retain their original meaning.
Shared callers on Claude Code/Cursor preserve their host-owned planning and mandatory
review gates. Codex-specific ownership and optional-review changes do not override them.

## Select by uncertainty and consequence

These are configurable initial settings for authorized phases, not timeless model IDs.
Resolve the latest supported family member and exact effort from current exposed runtime
metadata and official documentation at setup/dispatch; validate before selecting.

| Phase and eligibility | Family | Initial effort |
| --- | --- | --- |
| Normal planning | latest supported Sol | medium |
| Difficult architecture, conflicting evidence or consequential uncertainty | latest supported Sol | high first |
| Implementation from a complete settled plan | latest supported Sol | medium |
| Explicitly enumerated mechanical operations with objective verification | latest supported Luna | low |
| Optional separate review for a concrete unresolved risk | latest supported Sol | high |
| Consequential design/security escalation after recorded Sol impasse or capability failure | latest supported Astra | high; xhigh for justified hard analysis |

Route by uncertainty and consequence, never line count or the word easy. Do not add
an unconditional Astra consultation to ordinary work. Sol must first record the
specific unresolved question or failed capability; that receipt authorizes the
bounded Astra escalation. Luna is ONLY
for explicitly bounded mechanical operations such as approved text replacements,
formatting or explicit config edits with objective verification. A small behavior
change, an uncertain choice or a workflow-policy decision is not eligible: use Sol
with a settled plan, or return uncertainty to the separate Planner. Planning resolves
owning slice, contracts, edge cases, exclusions, verification and stop conditions
before implementation. A plan gap returns to planning; no weaker quality gate.

Record on the owning issue and brief: phase, exact model identifier, reasoning effort,
selection rationale, date, current capability evidence, operator authorization source
and override scope. Explicit operator choices win only within their stated scope.
Preserve exact active and resumed worker pins; a new model release or peer message
cannot change them. Historical #330–#332 Astra implementation pins remain scoped.
Missing capability, unavailable model/effort, ambiguous/conflicting scope, dependencies
or an earlier hard stop blocks dependent dispatch. No invented latest alias, silent
substitution, older-family fallback or unapproved effort increase.

Full-history forks currently inherit and cannot override model/effort; recheck the
exposed contract. Selected-model delegation uses supported limited/no-history forks
and a self-contained brief. If the orch cannot switch itself, use the separate Planner or an optional bounded
review at its assigned tier, record its output and preserve
implementation files, ownership and existing worker pins. Mid-chip changes require
an explicit recorded decision within operator authority; real forks need operator choice.
Exception: a current operator grant, as the [grant rule](operator-grant.md) says.

## Efficient coordination (#356)

Do not pass full conversation history by default. Use a compact self-contained brief with
goal and acceptance, scope and exclusions, ownership, dependencies, exact issue/comment references,
immutable base and original-start SHAs, absolute checkout and branch, trusted authorization,
exact model pin, gates, stops, and required contract paths. Resolve missing,
stale, or inaccessible sources before action. Reuse a viable worker for repair when it
preserves the correct checkout, pin, and repair ledger. Before replacing one, persist a
handoff with the current head/diff, unresolved findings, attempts, evidence, ownership,
and next targeted check. Replacement never resets repair counts or required gates.

If a concrete unresolved risk warrants separate review, record that risk and its scope.
The optional reviewer starts with product behavior evidence, then inspects the actual PR head/diff and affected boundaries. After repair, review the delta from the previously reviewed head plus affected
boundaries and current amendments. Retain initial evidence and record both heads, the
delta, findings, boundary coverage, and gate provenance. If initial coverage was
insufficient, obtain it before relying on delta review. Self-report is never approval.

Run each required gate once at the applicable head. Repeat or broaden only when changed
source affects it, it failed, or unresolved risk warrants it; record the reason, command,
head, and outcome. Batch independent reads, search before broad reads, bound excerpts and
transcript logs, and avoid unchanged reads. Keep full logs outside the transcript; record
their path and concise failure evidence. Use quiet bounded waits with backoff while preserving
active-task persistence. These practices never waive identity/base validation, smoke,
crucible, required behavior evidence, repair stops, or operator merge authority.

Evaluate context strategy separately from model routing. Hold the fixture, phase models,
efforts, gates, and rubric constant while comparing supported strategies such as full
history, compact brief, and reused-worker repair. Record context strategy; exact trial date,
model and effort; client/build/context/compaction settings; metering basis; tool and handoff
rounds; repair attempts; reconstruction and cache effects; elapsed time; acceptance; and
cost per accepted change. Record cached, uncached and cache-write input plus output and
reasoning counters where exposed. Deduplicate cumulative and forked counters. Missing
settings or usage are unavailable, not zero. Preserve raw records and provenance. Separate
subscription usage from dated API-equivalent estimates and provider/runtime/accounting
changes from workflow effects; do not compare unmatched conditions. Provider screenshots
are historical evidence only unless their authenticity, build, settings, date and metering
basis are verified. No paid run starts without current authorization.

Use the reusable [`$vl-handoff` checkpoint](../../vl-handoff/SKILL.md) at safe milestones.
It owns the continue/recommend-fresh decision, saved complete handoff and ready-to-paste
starter contract. Invocation creates no chat and resets no gate, lock, pin, authority,
review requirement or repair count.

## Accepted worker completion (#368)

Apply the [active-turn completion barrier](../SKILL.md#dispatch-and-active-turn-completion) before the parent final response.

A worker owns one settled task or slice with explicit exclusions, completion criteria,
assigned checkout/branch and durable issue/PR evidence. A PR opening or native completion
message is not accepted completion. The owning orch verifies the declared unit boundary,
required gates, product behavior evidence, any specifically requested review and current amendments; record acceptance or what remains
owed. Operator merge authority is separate. Keep the viable worker for related review
findings and repairs until that boundary, using the existing pins and repair ledger.

At accepted completion, save a compact result: outcome, issue/PR and exact head,
acceptance and gate/review evidence references, limitations or remaining obligations,
worker/environment ownership, needed checkout/branch/setup and lock/dependency state.
The parent consumes that result and evidence references; inspect raw child logs only
for a specific unresolved question. Completed workers receive no unrelated assignments.
A new unrelated unit gets a new compact self-contained brief, not the completed worker's
full history. Preserve needed environments and ownership. Release only task-owned locks
when the owning lifecycle allows it and no active or dependent work needs them.

Retirement means ending this unit's activity and unrelated reassignment, not chat archival
or worktree deletion. Use only lifecycle capabilities actually exposed by the host;
no destroy/dispose operation or memory, context or subscription release is established.
Child working histories are isolated from the parent; summaries return, while independent
child model/tool work adds workflow token use. Saved idle history alone does not establish
ongoing charges. Apply the parent's [Actionable intake and lifecycle](../SKILL.md#actionable-intake-and-lifecycle) before final.
Keep the existing continue/Compact/fresh-chat checkpoint for the parent.

## Repair ledger and stop

Initial detection/reproduction is not a repair attempt. One attempt is a documented
corrective change followed by targeted verification of the same unresolved defect/gate.
Before each attempt, record stable defect/gate ID, attempt ordinal, hypothesis,
proposed change and starting commit/diff. After it, record exact targeted check,
outcome/evidence and current state. Use one ledger per unresolved defect, including
related renamed gates. Keep it in lightweight owning-issue/PR receipts, not a new service.

| Defect/gate ID | Attempt ordinal | Hypothesis | Corrective change | Starting HEAD/diff | Targeted check | Outcome/evidence | Current state |
| --- | --- | --- | --- | --- | --- | --- | --- |
| <stable ID> | <1, 2, or detection/rerun> | <cause under test> | <change or none> | <SHA and diff> | <exact command/result> | <pass/fail/inconclusive + evidence> | <unresolved/resolved/stopped; consecutive unsuccessful count> |

Failed or inconclusive targeted verification is unsuccessful. A no-change rerun
neither adds a corrective attempt nor resets the count. Unrelated passes, renamed
errors/tests, a replacement worker, resumed session or new branch cannot reset the
same unresolved failure's count. At the second consecutive unsuccessful repair
attempt, STOP before a third correction. Persist the ledger, changes tried, exact
failed gate, current HEAD/diff, worktree/worker ownership and unresolved hypothesis
on the owning issue; return to the separate Planner, preserving files and exact pins.
All earlier hard stops apply immediately; this does not grant two attempts to
unapproved destructive operations or work beyond authority.

A meaningful targeted pass resolving the defect closes its entry; a later regression
retains linked history. A planning handoff never silently resets the count. Any revised
plan/repair allowance requires an explicit recorded Planner decision within
operator authority, preserving history; a real design fork stops for operator choice.
Exception: a current operator grant, as the [grant rule](operator-grant.md) says.

## Verification and receipts

Complete briefs, applicable tests/build, mandatory stack crucible, required product
workflow evidence and operator merge authority remain intact at every tier.
Separate review is optional for a concrete unresolved risk. Record the reason and scope.
Do not replace the removed unconditional reviewer with another mandatory review phase.
A requested reviewer uses Sol/high, with Astra escalation only under the phase policy.
The reviewer starts with behavior evidence and current issue/parent amendments.
Each requested new test identifies the distinct failure it catches.
The orch verifies acceptance evidence independently of implementer claims.

### Product behavior before test expansion (#380)

Read and apply the [shared impact and verification contract](../../vl-plan/references/impact-verification.md).
Use its proportional map, early integration and bounded checks within existing planning, repair and acceptance gates.

Every behavior plan names the starting state, actual UI/API/CLI action and observable result.
Verify affected persistence and integration boundaries. Exercise the smallest complete
workflow early, before expanding isolated unit coverage. If that workflow fails, return
to implementation. Green isolated tests cannot satisfy missing product evidence.

Add tests only for distinct acceptance behavior or a credible regression/failure.
Use the smallest set that proves those risks. Avoid implementation-mirroring assertions,
redundant permutations, arbitrary coverage targets and test-count goals. Broader coverage
needs a concrete failure or unresolved risk.

Use tests-only when automation proves the affected product behavior at the appropriate boundary.
Source/metadata/packaging checks cannot prove rendering, interaction, persistence or integration.
A narrow pure-function change can use its functional boundary without invented UI smoke.
If the real workflow is blocked, report **workflow not verified**, the exact blocker,
and the remaining action. Keep acceptance pending. Preserve live-only → Verifying
until actual confirmation. A task-owned preview may run with verified ownership and
explicit authorization. Shared-host smoke remains probe-never-manage.

For a new model or a broad recalibration, screen current independent benchmark
intelligence, coding/agentic performance, latency and price first. Challenge the
lowest applicable proven seat with the smallest matched Vilya fixture needed to test
skill adherence, repair rate or native transfer. Do not rerun a full matrix when the
screen eliminates a candidate or the route-specific probe settles the decision.

Optimize cost per accepted change including retries, review and rework. Record actual
phase settings, attempt counts, review findings and elapsed/usage evidence only where
available. Missing usage is unavailable, not zero. Token reduction is a goal, not a
savings guarantee; do not infer subscription savings from API prices. Source/packaging
and render tests validate instruction delivery, not runtime routing or full #329 acceptance.

## Acceptance examples — review semantically

| Scenario | Required disposition |
| --- | --- |
| Normal plan resolves contracts/edge cases and gates | Sol/medium planning, then Sol/medium implementation with the complete settled brief |
| Conflicting architecture evidence risks data loss | Sol/high first; if it records a specific unresolved consequential question, dispatch one bounded Astra/high consultation; xhigh requires separate hard-analysis rationale |
| Approved replacement of three named headings, expected text diff specified | Luna/low only for those enumerated edits; verify exact diff and applicable gates |
| One-line retry condition changes behavior | Reject Luna; Sol/medium from a settled plan or planning for unresolved choices |
| Implementer reports green gates | Verify actual behavior evidence and gates; optional separate review needs a concrete unresolved risk |
| Security boundary/design has consequential risk | Record the risk and request bounded Sol/high review where needed; Astra/high only after a recorded impasse or capability failure; xhigh only with justified hard-analysis rationale |
| Initial targeted gate fails | Detection only, zero repairs; record failure before corrective work |
| Corrective change 1 has failing targeted check | Attempt 1, unsuccessful count 1; preserve hypothesis/change/check evidence |
| Corrective change 2 has inconclusive targeted check | Attempt 2, unsuccessful count 2; STOP before third correction, issue ledger + planning handoff |
| No-change rerun or unrelated suite passes after attempt 1 | No new corrective attempt and count remains 1 |
| Gate renamed; worker replaced/resumed on another branch | Same stable defect and count carry forward; no retry budget reset |
| Credential/identity/ownership fails, or proposed action exceeds authority | Earlier hard stop immediately; two-repair rule grants no extra action |
| Latest family or requested effort is unavailable | Stop dependent dispatch; record limitation, no alias/substitution/fallback |
| Explicit Sol/high override only for issue A | Honor only A's scope; default Sol/medium for new issue B; preserve all active/resumed pins |
| Usage cannot be observed | Record unavailable, not zero or inferred savings |
| Meaningful targeted pass resolves defect; later regression occurs | Close entry on pass and link prior history for later regression |
| Same model and fixture, different context strategy | Compare acceptance, counters, handoffs, repairs, elapsed time and accepted-change cost; do not attribute the result to model routing |
| Repair needs the same checkout and pin | Reuse the viable worker and ledger; replace only after a durable handoff, without resetting attempts |
| Required gate passed and source is unchanged | Reuse the exact-head evidence; rerun only for failure, affected changes or unresolved risk |
| PR opened, native completion received, required workflow evidence still owed | Keep the unit pending; self-report/native completion is not accepted completion |
| Related review finding before accepted completion | Keep the viable worker, exact pin and ledger for the same unit's repair |
| Unit accepted by orch; unrelated issue is next | Save compact result/evidence and ownership; end this unit and use a new compact brief for unrelated work |
| Accepted unit still has a needed checkout/setup or dependent lock | Preserve environment/ownership; release only task-owned locks when lifecycle allows and no dependency needs them |
| Completed child history remains inspectable | No disposal, parent-context contamination, ongoing idle-charge or memory-release claim; use exposed lifecycle only |

## Installed update route

Existing verified whole-folder junctions update when their canonical Vilya checkout
receives the reviewed merge/pull. Reload the session and read the resolved current
SKILL.md plus this reference; a stale loaded manifest is not an update. Preserve and
reconcile divergent copies before reinstalling. Install/link the complete skill folders,
including references; registry raw SKILL.md alone is not a complete instruction bundle.
Generated registry folders copy this resource with the manifest. This change adds no
installer rewrite, telemetry, product config model catalog or runtime router.
