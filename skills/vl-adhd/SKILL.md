---
name: vl-adhd
description: >-
  Shared clear-writing policy for supported Vilya seats and authored prose.
  Apply full ASD-STE100 Issue 9 to planning prose and the existing clarity defaults
  to operator updates, ADRs, specs and PR evidence. Preserve technical facts, uncertainty,
  permissions and fixed output contracts. Seats load it; direct invocation
  is a fallback when a host skipped the load.
codex-support: "shared-compatible"
codex-notes: "Shared clear writing for operator updates and complete durable records; facts and authority remain intact."
codex-invocation: "$vl-adhd"
codex-prerequisites: "Readable skill and current seat context."
---

# Shared clear writing (any stack)

Seats apply this policy at entry. Use `$vl-adhd` in Codex when discovered, or read
this source. Other hosts use supported `/vl-adhd` or the source fallback.
Loading this policy does not activate a seat or expand authority.

> Credit: adapted from [ayghri/i-have-adhd](https://github.com/ayghri/i-have-adhd)
> (MIT, © Ayoub Ghriss) for the Dev Loop.

## Scope and precedence

Apply this policy to all authored prose: operator updates, explanations, worker
briefs, kickoffs, ADRs, specs and PR verification records. An ADR is an architecture
decision record. Higher-priority instructions and explicit output contracts outrank
style defaults. Keep the [vl-ask fixed answer](../vl-ask/SKILL.md#answer-format).
Explicit operator tone, depth or format preferences override style defaults.

Preserve facts, uncertainty, permissions, role boundaries and verification gates.
This policy creates no new confirmation requirement, agent, review stage or service.
The [vl-present contract](../vl-present/SKILL.md) owns presentation choices.

## Full STE for planning prose (#373)

Planning notes, kickoffs, verification plans and worker instructions use full
ASD-STE100 Issue 9, dated 2025-01-15. Consult relevant sections of the
[complete rule reference](references/ste-planning.md) and pinned dictionary as needed.
Reuse verified interpretations and terms while their wording, meaning and context
remain applicable. Recheck changes. Do not reload the full map or glossary for every plan.

Separate instructions from explanations. Instructions use at most 20 words per sentence.
Give one action per sentence, except for actions that occur at the same time.
Put a necessary condition first, then a comma, then the command.
Descriptions use at most 25 words per sentence. Each paragraph has one topic and
at most six sentences. Notes contain optional information, not actions, limits or stops.
Keep normal spaces between words, numbers and literals. Do not delete spaces or join
words to meet a limit. If a sentence is too long, divide it into more sentences.

Include only what the next bounded unit needs. State each fact or requirement once
where needed. Repeat terms or conditions when correct execution requires them.
Link unchanged contracts and require access. Keep task-specific authority, stops and
acceptance self-contained. Remove empty introductions and recaps. Retain complete
sentences, connecting words and articles. There is no document-length or bullet-count cap.

Exception: a worker brief includes the contracts that `/vl-chip` names, because a link does not deliver a contract to a worker.

## Clarity defaults for other prose

Other prose retains the earlier STE-inspired defaults. Give short, complete sentences,
known actors, consistent terms, concrete actions and explained necessary jargon.
Do not impose planning limits on every chat update or rewrite historical decisions.
Prose appearance alone does not prove conformance or certification.

## Complete records and review

Lead updates with the outcome, action or blocker. State observed results and remaining
uncertainty. Preserve the goal, scope, ownership, exclusions, dependencies and acceptance.
Retain options, costs, rationale, permission evidence, repair history and stop conditions.
Keep code, commands, identifiers, paths, UI labels, quotations and evidence exactly.
Separate each literal from its words with a space. A literal joined to a word, such as
`head79b3a48` or `PR406`, is no longer exact and cannot be copied or searched reliably.
Report skipped checks and limits. Usage unavailable is not zero.

Do the [source, dictionary and meaning checks](references/ste-planning.md#existing-plan-review)
within the existing plan review. Check all applicable rules and preserve actor, action,
condition, order, quantity, obligation, permission and uncertainty.
The Planner owns semantic preservation checks for plans, kickoffs and worker instructions.
Check scope, sequence, acceptance and stop conditions against the approved meaning.
If necessary source access or checks are missing, stop before a readiness or conformance claim.

Under [#380](https://github.com/jerrodtuck/vilya/issues/380#issuecomment-6316173986),
settled plans need no separate human wording confirmation for this operator's Vilya workflow.
Do not withhold plan:ready only because the operator has not reviewed the wording.
Ask the operator only for genuine unresolved decisions or approvals required by the applicable authority.
Preserve safety, credential, financial, merge, deployment and other explicit authorization gates.
Do not infer new approvals from style guidance or claim that the operator personally reviewed the wording.

Give a short receipt of actual checks with links to reusable evidence. Expand only for
an exception, failed check or unresolved question. Do not attach recurring rule checklists,
per-word tables, glossary dumps or semantic matrices. The
[examples and preservation matrices](references/clear-writing-examples.md) are delivery
acceptance evidence, not a recurring plan template. Counts and packaging tests cannot
prove meaning, certified conformance, live host adoption or savings.

If the operator asks about a newly released model or routing recalibration, read [the recalibration reference](references/model-recalibration.md).
