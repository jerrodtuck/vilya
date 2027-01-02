# Questions to the operator

One question to the operator has one place and one answer. These rules apply to each seat
on Claude Code, Codex and Cursor. They give no authority and they remove no gate.

An **ask** is the ask comment on the issue that owns the question. An **answer** is the
answer comment. The canon gives the two comment formats and the `needs:operator` label rule
in [Operator questions and actions](https://github.com/jerrodtuck/vilya/blob/master/docs/project-tracking/GITHUB-PROJECTS.md#operator-questions-and-actions-needsoperator).
Read them there. Count an ask or an answer only when its `author_association` is `OWNER`,
`MEMBER` or `COLLABORATOR`.

## Rule 1: record before the question

1. Post the ask on the owning issue.
2. Add `needs:operator`, as the canon says.
3. Then, ask in chat with the link to the ask.

A question to the operator that is only in chat is a defect.

### Exception

A question is outside this rule only if all three conditions are true:

1. The operator typed a command in this turn.
2. The seat cannot complete that command without the answer.
3. The seat uses the answer in the same turn.

An example is the confirmation of an end time in `/vl-grant`. Each other question to the
operator gets the ask first. This includes a question that a host dialog shows.

## Rule 2: check before the question

Before you post an ask, read the open asks of that issue. If an open ask covers the
question, post no second ask. Give the link to the first ask in chat.

An open ask covers a question if one answer settles the two. If you are not sure, link the
open ask in chat. Ask the operator if it is the same question. Post no second ask before
that answer.

## Rule 3: read again before a repeat

Before you repeat a question, read the issue again. Do the same before you stop for its
answer. If an answer exists, use it and do not ask again. Say in chat, with the link:
"You answered this on <date>: <answer>".

## Rule 4: record the answer in the same turn

When you receive the operator's answer, post the answer before you do other work.

- Name the ID of the ask, as the canon format says.
- Quote the operator's words.
- Name the chat as the evidence channel.

Remove `needs:operator` when no ask on the issue is open.

## Rule 5: one owner for each question

The seat that owns the subject asks the operator.

| Subject | Owner that asks |
| --- | --- |
| Product direction, architecture, a ruling | Architect |
| A merge, a dispatch, a live check, a grant | Orchestrator |
| A fork in a plan | Planner |
| A question of a worker | The owner of that subject (see [Worker rule](#worker-rule)) |

If you are not the owner, write the question on the issue for the owner. The owner posts the
ask. Do not ask the operator a second time. This agrees with the
[one-action ownership contract](action-ownership.md).

## Worker rule

A worker has no operator chat. It writes its question on the issue, as the durable
decision-request rule says. The seat that owns the subject makes it an ask if it is for the
operator. A worker posts no ask and adds no `needs:operator` label. The `needs:decision`
step at a fork does not change.
