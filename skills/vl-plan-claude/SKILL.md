---
name: vl-plan-claude
description: Claude Code Planner entry. Use the existing Fable setup and intake Monitor to deliver shared Planner outputs.
codex-support: "other-host-only"
codex-notes: "Claude Code Planner adapter; Codex uses vl-plan-codex."
codex-invocation: "Not applicable in Codex; use $vl-plan-codex."
codex-prerequisites: "Claude Code host, complete vl-plan and vl-plan-claude folders, GitHub access and supported Monitor tools."
---

# Planner — Claude Code

## Codex boundary — stop here

Do not execute the procedure below in Codex. Use [$vl-plan-codex](../vl-plan-codex/SKILL.md).
Cursor retains [/vl-plan](../vl-plan/SKILL.md) and its own adapter.

Read and apply the full [shared Planner role contract](../vl-plan/references/planner-contract.md) before planning.
A missing shared resource stops planning before a readiness claim.
Use /vl-plan-claude on supported Claude Code. /vl-plan remains its compatibility route.

## Seat and model setup

One Fable Planner per repo remains separate from the Sonnet orchestrator and chips.
Start with claude --model fable or the verified equivalent model selector.
Do not claim spawn_task can pin Fable. Preserve existing private chip setup and active pins.
Read the [seat reminder](../vl-orch-codex/references/seat-entry.md) and
[naming contract](../vl-handoff/references/seat-naming.md) at first seating/reseating.
Use <repo-short>-plan where supported; preserve human titles and exact identities.
A session directory is not a rename API. Use observed capability/readback or manual fallback.

## Intake and delivery

Before startup intake, scheduled invocation or rearm, apply the [scoped pause guard](../vl-orch-codex/references/board-intake.md#coordinated-pause-intake-and-resume-intake).
The owning orch coordinates one command through actual exposed Monitor controls or authorized seat consumption, preserving host confirmations.
During pause, perform zero new queue checks; retain current planning and necessary in-flight handoffs.
Resume only previously active authorized mechanisms with saved settings; retain independent pauses and report missing control as pending.
These rules override the keep-running instructions below; no routine is created to pause it.

Use the supported Claude Monitor tool for the existing Planner-owned needs:plan intake.
Read and apply the full [shared board-intake contract](../vl-orch-codex/references/board-intake.md).
Use REST and initial reconciliation, then idle delays 30, 120, 120, 300, 300, 600 seconds.
Verify Monitor minimum cadence; document any supported fallback and detection delay. Honor Retry-After.
Keep one healthy poller across drains. Persist pending/emitted/consumed revisions and reconcile durable ACKs on restart.
Wake only for relevant changed work; paginate fully and cover edits and parked answers.
Keep unchanged checks silent in the watcher layer. Never hot-poll GraphQL or seed away pending work.
Never arm process/completion self-watches. The orch owns the standing plan:ready completion poller.
Do not substitute Codex automation or Cursor notify_on_output.
Do not substitute an exit-only shell loop for the Monitor, except for the longer idle check below.
The Monitor ends after 30 minutes at most (measured 2026-12-28, #447). A restart continues at the saved backoff step.
A quiet restart gives one short line and no summary. Record each own write; the watch does not report it.
After 4 quiet expiries, use the [longer idle check](../vl-orch-codex/references/board-intake.md#longer-idle-check-447).
Its only authorized mechanism here is a background shell that exits at a new relevant revision or after 60 minutes at most.
Apply the stated risk rule: at each turn, start the watch again if the shell passed its deadline with no exit notice.
Missing Monitor capability leaves intake unverified; report the exact missing obligation.

Write kickoff and verify plan on the issue. Remove needs:plan and add plan:ready when ready.
Resolve counterpart role, board, repo and exact session ID through the exposed Claude session directory.
A Remote Control roster row is transport attachment, not seat presence.
An offline transport row does not establish that the architect is absent.
Claude Desktop send_message requires its host confirmation. Do not promise unattended chat delivery.
Use the durable issue even when no authorized chat transport is available.
Queued delivery is not acknowledgement or a ruling. Re-read issue answers before escalation or ending.

## Handoff

Preserve Claude's existing host-scoped review rules; Codex's optional review policy does not replace them.
Hand the settled issue artifacts to the owning orch. Never dispatch, implement or merge.
Preserve exact identities, pins, ownership, repair ledger, evidence and remaining obligations.
Use [vl-handoff](../vl-handoff/SKILL.md) before recommending fresh chat.
The successor reads this adapter and shared contract, then reconciles live state.
Do not borrow Codex or Cursor tools or claim live adoption from source checks.
