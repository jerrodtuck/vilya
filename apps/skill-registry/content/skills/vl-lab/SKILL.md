---
name: vl-lab
description: Reserve, test and return a shared disposable Windows lab VM through its configured guarded harness.
codex-support: "codex-adapted"
codex-notes: "Shared procedure; runtime integration and allocation must be verified."
codex-invocation: "$vl-lab"
codex-prerequisites: "Complete folder, approved run, configured Windows host and canonical lease-capable resources."
---

# Shared Windows lab

Use `$vl-lab` on Codex or `/vl-lab` on Claude Code and Cursor.
Read the actual host adapter: [Codex](references/codex.md), [Claude Code](references/claude-code.md), [Cursor](references/cursor.md).
In a lab session, read the [lab session rule](references/lab-session.md) first and follow it.
Installation does not allocate a VM or authorize a run.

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

## Canonical implementation and host gate

Resolve the complete installed skill folder. All hosts use its `resources/test-vm` directory as the single executable implementation.
The canonical resources include `Reserve-TestVm.ps1`, `Get-TestVmReservation.ps1`, `Checkpoint-TestVm.ps1`, `Invoke-TestVm.ps1`, `Complete-TestVmReservation.ps1` and `Reconcile-TestVmReservation.ps1`, exceptional `Resume-TestVmReturn.ps1` and the operator-only `Reset-LabSlot.ps1`.
Read the [execution contract](resources/test-vm/README.md) before invocation. Product configuration supplies exact host, VM, baseline, approved scenario and artifact paths.
For each slot of the lab settings the default verifier is the shipped standard baseline verifier, `resources/test-vm/TestVm.BaselineVerifier.ps1`.
A product writes its own reviewed verifier only when it needs extra checks. That verifier must meet the same contract.
Use Windows PowerShell 5.1 with Hyper-V and PowerShell Direct, as a member of Hyper-V Administrators. Elevation is not necessary. Without the authorized host route, STOP before reservation or mutation.
Vilya owns this engine. Anor product scenarios remain product-owned. The 2026-12-20 [consumer check](https://github.com/jerrodtuck/vilya/issues/413#issuecomment-7882658639) found one legacy copy, Anor `scripts/test-vm/`. It changes VMs with no reservation check and does not forward to this engine. That gap is open with the Anor board on [anor #825](https://github.com/jerrodtuck/anor/issues/825) ([finding](https://github.com/jerrodtuck/vilya/issues/413#issuecomment-7882662028)). CygNetMCP has no VM mutator; its seats run this engine directly. The `jestrion` organization is not verified. On that date the host skill folders did not hold this skill; the operator install and its readback are owed on [#413](https://github.com/jerrodtuck/vilya/issues/413#issuecomment-7882653154).
Never use those legacy copies to bypass canonical ownership or a host gate.

## Lab settings

The values of your lab are in `%LOCALAPPDATA%\Vilya\Lab\lab-slots.json` on the lab computer, not in the skill.
The guide section "Settings of your lab" tells you how to make the file.
Only the operator changes the settings file, or a lab session in a turn where the operator is present and named the change.
A worker or a chip never writes it. A worker that finds a wrong entry stops and reports on the owning issue.
After each change, run the read-only slot check, `resources/test-vm/Test-TestVmLabSlots.ps1`.
`Reserve`, `Invoke`, `Checkpoint`, the session start and `Reset-LabSlot.ps1` stop when the file is not the file that last passed that check on this computer.
`Complete` and `Resume` do not compare. They revert only the VM and the baseline that the lease recorded.

## Status and reservation

Resolve configured host, exact VM GUID, approved baseline checkpoint and revision, owner repo/issue/session/run and UTC expiry. Friendly names and board columns are insufficient identities.
Project16 is queue visibility. Cyg provisioning owns the two slots; Provisioning or missing measured identity/baseline means unavailable. Keep #360 deferred.
Read actual holder, generation, expiry, VM state and dirty journal. An uncertain holder, expired grant or abandoned mutex requires owner/worker/VM reconciliation; it never grants takeover.
Acquire the host-local durable reservation atomically and read it back before mutation. Bind unique token and monotonic generation to the exact identities. Protect token material locally; status and board output exclude it. Never publish it in ordinary logs.
All mutation paths, including legacy entries, must validate the current grant inside the existing `Global\NaryaTestVm-$VmId` serialization. Keep `<VMId>.json` authoritative for dirty work and versioned lease metadata beside it.
The canonical entries return local `ReservationPath`, token and generation. The runner and legacy mutators must validate them. One canonical process owns each transition. Do not hold its mutex in a parent while a child reacquires it. Command exit and attended restart do not release ownership.
Project safe owner/issue/window/run/state to the board. Failed publication retains ownership with visibility pending; stale generations cannot overwrite newer allocation.

## Host session

There are two documented entries; the execution contract section "Which entry to use" has the table.
For a product scenario run with a protected plan, use `Invoke-TestVmSession.ps1 -PlanPath <protected-plan> -ApprovedPlanHash <independent-pin>`. Run its native `-PreflightOnly` before host entry; read the execution contract for exact frozen role/plan fields.
For an attended Vilya baseline or maintenance cycle, use the canonical entries with the standard verifier: Reserve, Checkpoint, guarded Ready, Invoke with `-NamePrefix` set to the name prefix of your lab VMs, Complete.
`resources/test-vm/Invoke-LabTest.ps1` runs that attended cycle as one command, with no UAC prompt for a member of Hyper-V Administrators; the [lab runbook](https://github.com/jerrodtuck/vilya/blob/master/docs/lab/RUNBOOK.md) shows how to run it.

Use one appropriately authorized Windows PowerShell 5.1 session of a member of Hyper-V Administrators for the complete reserve, test and return cycle. Elevation is not necessary.
Owned child operations run within that session; do not request elevation for a command.
The engine refuses a caller without that right. An Administrator who is not elevated and is not in the group gets one UAC prompt from a session entry or from `Invoke-LabTest.ps1`.
Preserve the host right check. Do not add a privileged service or change UAC policy.
Normal guest access uses the existing per-VM DPAPI enrollment without a prompt or vault unlock.

## Guest access

Use guest-local `lab-admin` and the disposable pair-only password established by the provisioning owner.
Enroll CurrentUser DPAPI once per VM ID under the actual runner Windows identity. Keep the recovery login in 1Password outside normal execution.
Normal runs load protected per-VM credentials without prompts or vault access. Missing or mismatched data stops with an explicit setup recovery step.
Only approved initial setup uses interactive enrollment. Do not print passwords, blobs or tokens.

## Snapshot and test

Keep the immutable approved baseline distinct from a run checkpoint. Record actual host/VM/checkpoint identities and reset/retention information. Never replace a clean baseline with dirty state.
Under the current grant, create the run checkpoint through the accepted guarded entry, then invoke the existing approved scenario. Preserve the grant across linked restarts and attended commands.
The guarded entry records the run checkpoint ID and name in the lease. A checkpoint made by a direct Hyper-V call has no record, and the return never removes it.
An artifacts path can have 138 characters for a session plan and 148 for the canonical entries; each entry refuses a longer path before any lease change (execution contract section "Artifacts path limit").
Reserve refuses below the configured free-space minimum and writes no lease. Read the execution contract sections "Run checkpoints" and "Free-space gate".
No VM creation/deletion, baseline replacement, force recovery or provisioning follows from this skill. The one exception is the operator's own reset in "Operator reset" below; a worker never runs it. Use existing ordinary run authorization; stop for real elevated-access, ownership or destructive-scope gates.

## Return and release

Export required evidence before reset. Under the same reservation restore the selected approved baseline, then verify actual guest readiness, baseline-specific inventory and disk-chain integrity. A successful command exit alone proves neither restore nor readiness.
The standard verifier does these checks for each slot of the lab settings. It writes its evidence into the run's own artifacts folder from Context.
After the verification passes, the return removes the run checkpoints that this run recorded, newest first, and verifies again. It removes only a recorded leaf checkpoint that is not a baseline and not the current parent. It retains and records any other.
Each return refuses below the configured free-space minimum before it writes Returning.
Only after all checks pass mark Available and relinquish the grant. Failed export, failed restore, failed removal, interruption or uncertain verification retains Blocked/unavailable ownership; no automatic force or retry.
Guest rollback does not undo external CygNet/database/service writes. Product owners retain their cleanup obligations. Preserve the protected source and other slot.

## Networked run

A slot has no network by default. A slot can have the optional key `network` in the lab settings.
A run is networked only when it asks for the network. The engine then connects the adapter under the reservation and disconnects it at the checked return.
The switch and its routes belong to the operator. The engine creates no switch.
A networked run can write to hosts outside the guest. The rollback does not undo those writes: the product cleans up.
Each networked run needs the operator's approval. The request of the run names the hosts and the data that it changes.
Read the execution contract section "Networked run".

## Operator reset

`Reset-LabSlot.ps1 -Slot <slot>` is the operator's reset path for a lab slot on this host ([#429](https://github.com/jerrodtuck/vilya/issues/429)). Read the execution contract section "Operator reset".
Only the operator runs it, directly at an interactive elevated Windows PowerShell console. A session plan, a scenario and a worker script never call it. A worker never runs it or asks for it in a brief.
The operator can also test by hand in Hyper-V Manager ([lab runbook](https://github.com/jerrodtuck/vilya/blob/master/docs/lab/RUNBOOK.md), "Quick manual test"). That test has no reservation. An agent never does it.
The command refuses without elevation, in a non-interactive host and when a script calls it. A refusal changes nothing.
It restores the recorded baseline and removes only the checkpoints below it. The baseline and its ancestors, such as `clean-windows`, stay.
Then it starts the VM and runs the standard verifier. It releases the lease `Available` with a new generation and no token only when each step passes.
Otherwise the lease stays `Blocked` with no grant, and the operator can run the command again. The engine never starts a reset.
It refuses while a live process holds the VM lock. An unexpired `Reserved` lease or an unreadable lease file needs `-Force`.
Before the first change it prints the lease, the journal and each checkpoint that it discards. It asks no question.
The reset discards guest results that no one exported. When those results are important, use a checked-return recovery mode before the reset.
The read-only status shows `last_operator_reset`. When a worker's grant fails and that field names the worker's own generation as ended, the worker stops and reports. It starts no recovery work.
No person or agent edits or releases a lease file by hand. This command is the one supported release outside the checked return.

## Recovery boundary

Keep Reconcile read-only. For Blocked, expired or interrupted ownership, require independently trusted human recovery authority and protected observed reconciliation evidence.
For a slot on this host, the operator's own elevated run of `Reset-LabSlot.ps1` is that authority. A recovery record and a hash pin are not necessary ([#429](https://github.com/jerrodtuck/vilya/issues/429#issuecomment-7922047768)).
Use Resume-TestVmReturn only for checked return under the same token/generation. Explicit PreStaging authority can return an unexpired owned grant after actual guest marker and preflight evidence checks. Its renewed ReturnOnly grant cannot execute scenarios or checkpoints.
For an existing staged guest that is Off, RecoverExistingGuestFromOff requires explicit evidence-only boot authority, genuine journal-bound GuestRoot and reviewed startup safety. It never permits product re-entry.
For an Off slot that was already restored after a genuine export, ExistingVerifiedExport confirms the frozen export in place of a new export; read the contract for its record and checks.
For a return that failed before any GuestRoot existed, Unstarted uses host-only protected evidence and a Clean baseline journal, and refuses a Dirty journal, a GuestRoot or a guest marker claim.
Read the execution contract for exact record fields, custody and consumed-authority rules. Missing or ambiguous authority preserves unavailable ownership.

## Evidence and limits

Record UTC, exact harness revision and identities, safe ownership/generation, export reference, actual checks and board readback. Keep secrets local.
Source review or simulation cannot prove live locking, stale-token denial or verified return. Reuse one provisioning-owner allocation for the coordinated two-slot acceptance; do not duplicate provisioning or product writes for proof.
Record unavailable hosts as unverified. Refs #402 remains open for external consumer adoption and live acceptance.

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
