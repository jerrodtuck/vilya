---
name: vl-lab
description: Reserve, test and return a shared disposable Windows lab VM through its configured guarded harness.
codex-support: "codex-adapted"
codex-notes: "Shared procedure; runtime integration and allocation must be verified."
codex-invocation: "$vl-lab"
codex-prerequisites: "Complete folder, approved run, configured Windows host and accepted lease-capable Anor harness."
---

# Shared Windows lab

Use `$vl-lab` on Codex or `/vl-lab` on Claude Code and Cursor.
Read the actual host adapter: [Codex](references/codex.md), [Claude Code](references/claude-code.md), [Cursor](references/cursor.md).
Installation does not allocate a VM or authorize a run.

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.

## Integration gate

Resolve the configured Anor harness checkout and exact revision. Reuse `scripts/test-vm`; never copy a runner into a product.
Anor PR838 at `ea2f59e8144611cc4cd75c66771f530d5e436e70` supplies `Invoke-TestVm.ps1`, a command mutex and dirty journal. It does not establish a durable attended reservation.
The accepted source proposal uses `Reserve-TestVm.ps1`, `Get-TestVmReservation.ps1`, `Complete-TestVmReservation.ps1` and `Reconcile-TestVmReservation.ps1`. These entries are absent at the reviewed revision. Obtain the accepted Anor revision, parameters and capability evidence before publishing executable invocation instructions.
If that interface is absent or incompatible, STOP before reservation or VM mutation. Report the exact missing capability on the owning issue. Never fall back to direct legacy reset/checkpoint commands.

## Status and reservation

Resolve configured host, exact VM GUID, approved baseline checkpoint and revision, owner repo/issue/session/run and UTC expiry. Friendly names and board columns are insufficient identities.
Project16 is queue visibility. Cyg provisioning owns the two slots; Provisioning or missing measured identity/baseline means unavailable. Keep #360 deferred.
Read actual holder, generation, expiry, VM state and dirty journal. An uncertain holder, expired grant or abandoned mutex requires owner/worker/VM reconciliation; it never grants takeover.
Acquire the host-local durable reservation atomically and read it back before mutation. Bind unique token and monotonic generation to the exact identities. Protect token material locally; status and board output exclude it. Never publish it in ordinary logs.
All mutation paths, including legacy entries, must validate the current grant inside the existing `Global\NaryaTestVm-$VmId` serialization. Keep `<VMId>.json` authoritative for dirty work and versioned lease metadata beside it.
The accepted entries return local `ReservationPath`, token and generation. The runner and legacy mutators must validate them. One Anor process owns each transition. Do not hold its mutex in a parent while a child reacquires it. Command exit and attended restart do not release ownership.
Project safe owner/issue/window/run/state to the board. Failed publication retains ownership with visibility pending; stale generations cannot overwrite newer allocation.

## Snapshot and test

Keep the immutable approved baseline distinct from a run checkpoint. Record actual host/VM/checkpoint identities and reset/retention information. Never replace a clean baseline with dirty state.
Under the current grant, create the run checkpoint through the accepted guarded entry, then invoke the existing approved scenario. Preserve the grant across linked restarts and attended commands.
No VM creation/deletion, baseline replacement, force recovery or provisioning follows from this skill. Use existing ordinary run authorization; stop for real elevated-access, ownership or destructive-scope gates.

## Return and release

Export required evidence before reset. Under the same reservation restore the selected approved baseline, then verify actual guest readiness, baseline-specific inventory and disk-chain integrity. A successful command exit alone proves neither restore nor readiness.
Only after all checks pass mark Available and relinquish the grant. Failed export, failed restore, interruption or uncertain verification retains Blocked/unavailable ownership; no automatic force or retry.
Guest rollback does not undo external CygNet/database/service writes. Product owners retain their cleanup obligations. Preserve the protected source and other slot.

## Evidence and limits

Record UTC, exact harness revision and identities, safe ownership/generation, export reference, actual checks and board readback. Keep secrets local.
Source review or simulation cannot prove live locking, stale-token denial or verified return. Reuse one provisioning-owner allocation for the coordinated two-slot acceptance; do not duplicate provisioning or product writes for proof.
Record unavailable hosts as unverified. Refs #402 remains open for Anor integration and live acceptance.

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


