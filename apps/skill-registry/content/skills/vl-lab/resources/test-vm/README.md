# Canonical Windows lab engine

Resolve this directory from the complete installed vl-lab folder, not from the product checkout.
Run entries from a Windows PowerShell 5.1 session of a member of Hyper-V Administrators; elevation is not necessary (see Host right). Supply exact allocated VM and approved checkpoint GUIDs.
No slot is allocated by installation. A slot stays Blocked until the provisioning owner grants the finite run.
The values of your lab are not in this folder. See [Settings of your lab](#settings-of-your-lab).

## Host right

Each cycle entry accepts a caller whose token has the group Hyper-V Administrators enabled, or an elevated Administrator.
A deny-only group entry does not pass. The engine refuses each other caller, with a message that names the group.
An Administrator who is not elevated and is not in the group gets one elevated child, and thus one UAC prompt, from `Invoke-TestVmSession.ps1` and `Invoke-LabTest.ps1`.
The operator reset is different: it needs an elevated console (see Operator reset).

## Remote route

A second account can run cycles on the lab computer through SSH: a local standard account in Hyper-V Administrators (#441).
The key, the operator visit, a cycle through the route and the removal of the route are in the lab runbook `docs/lab/RUNBOOK.md`, section "Remote route".
In the commands below, replace each value in `< >`. Do not put a computer name, an address or an ID in an issue or in Git.

**Shared rights.** The lease folder `%ProgramData%\NaryaTestVm` and each VM lock accept the group Hyper-V Administrators.
Each member of that group on a lab computer can read and write each lease, and thus can read its token. The token prevents an error between runs, not an act by a member of the group.

- The folder: inheritance off; the account that created it, SYSTEM and Administrators have full control; Hyper-V Administrators has read and change. The lease, the journal and their temporary files inherit these rights.
- A lease write reads the list first. It sets the list only when it differs.
- A caller that finds a different list and cannot set it stops before the write. The message names the folder and the repair: one lease write by the account that created the folder, or by an elevated administrator.
- The first lease write after an engine update repairs an earlier folder.

The credentials, the settings file and its check record, the session plans, the pre-staging evidence and the exports stay for one user.

### Commands of the visit that use the engine

These are step 9 of the visit in the lab runbook. The operator does them on the lab computer.

**Enroll the guest credential of each VM.** Each prompt asks for the guest password. In the window of the account, set `$engine` to the folder of step 8:

```powershell
$engine = "$env:LOCALAPPDATA\Vilya\LabEngine\visit"
```

```powershell
. "$engine\TestVm.Common.ps1"
```

```powershell
. "$engine\TestVm.Credential.ps1"
```

```powershell
$settings = Get-Content "$env:LOCALAPPDATA\Vilya\Lab\lab-slots.json" -Raw | ConvertFrom-Json; foreach ($slot in $settings.slots) { $null = Register-TestVmCredential -Path "$env:LOCALAPPDATA\Vilya\Lab\credentials\$env:COMPUTERNAME-$($slot.vm_id).bin" -ExpectedUserName $settings.guest_user -VmId $slot.vm_id }
```

Check: one login to one guest passes. The VM must be `Running`.

```powershell
$slot = $settings.slots[0]; Invoke-Command -VMId $slot.vm_id -Credential (Get-TestVmCredentialFile "$env:LOCALAPPDATA\Vilya\Lab\credentials\$env:COMPUTERNAME-$($slot.vm_id).bin" $settings.guest_user $slot.vm_id) -ScriptBlock { 'guest login passed' }
```

**Probe line P8, with the two windows open.** In a normal window of your account, take the lock of the empty ID, which no VM has:

```powershell
$engine = "<engine folder of your installed skills>"
```

```powershell
. "$engine\TestVm.Runner.ps1"; $lock = Enter-TestVmLock ([guid]::Empty)
```

In the window of the account:

```powershell
. "$engine\TestVm.Runner.ps1"; Enter-TestVmLock ([guid]::Empty)
```

Pass: `VM is reserved by another process`. Fail: an `access denied` error. Then release the lock in your window:

```powershell
$lock.ReleaseMutex(); $lock.Dispose()
```

**Probe line P11, first part.** In the same window of your account, write a lease with no token in a separate probe folder:

```powershell
Write-TestVmLease "$env:ProgramData\VilyaLabProbe\probe.lease.json" @{ version = 1; host_id = $env:COMPUTERNAME; generation = 1; state = 'Available' }
```

### Copy the engine to the lab computer

The client computer copies its own engine folder at a commit that it names. The account needs no Git and no internet.
In the main clone of Vilya on the client computer, with no local change in the engine folder:

```powershell
$labHost = "<address of the lab computer>"
```

```powershell
$commit = git rev-parse HEAD; $source = "skills\vl-lab\resources\test-vm"; git status --porcelain $source
```

Copy to a new folder for each commit. Do not copy to a folder that exists.

```powershell
scp -r $source "vilya-lab@${labHost}:AppData/Local/Vilya/LabEngine/$commit"
```

Compare the two sides. The command prints nothing when the file lists are equal.

```powershell
$root = (Resolve-Path $source).Path; $here = Get-ChildItem $root -Recurse -File | ForEach-Object { "$((Get-FileHash $_.FullName).Hash) $($_.FullName.Substring($root.Length + 1))" }
```

```powershell
$there = "`$root = `"`$env:LOCALAPPDATA\Vilya\LabEngine\$commit`"; Get-ChildItem `$root -Recurse -File | ForEach-Object { `"`$((Get-FileHash `$_.FullName).Hash) `$(`$_.FullName.Substring(`$root.Length + 1))`" }" | ssh "vilya-lab@$labHost" powershell -NoProfile -Command -
```

```powershell
Compare-Object $here $there
```

### The probe

Run the probe from the client computer before a real cycle. It starts no VM and uses no lease token. Report each line as pass or fail, with the exact error of each failure.

A line with a command in the column runs on the lab computer. Send it through SSH in this form, where `$engine` is the engine folder of the commit:

```powershell
'$engine = "$env:LOCALAPPDATA\Vilya\LabEngine\<commit>"; <command of the line>' | ssh "vilya-lab@$labHost" powershell -NoProfile -Command -
```

| # | Command | Pass means |
| --- | --- | --- |
| P0 | From the client: `ssh "vilya-lab@$labHost" whoami`; the same with `-o PubkeyAuthentication=no`; the same for a different account (one attempt each) | The first succeeds. The two others are refused. |
| P1 | `whoami /groups` | No `S-1-5-32-544` line. `S-1-5-32-578` is an enabled group. The integrity level is `Medium`. |
| P2 | `$env:LOCALAPPDATA; $env:ProgramData`, and the compare of "Copy the engine" | Both have values. The file lists are equal. |
| P3 | `Get-VM -Id <VM ID>`; `Get-VHD -Path (Get-VMHardDiskDrive -VM (Get-VM -Id <VM ID>))[0].Path` | Both return. |
| P4 | `powershell -NoProfile -File "$engine\Test-TestVmLabSlots.ps1"` | Each slot passes. |
| P5 | `Add-Type -AssemblyName System.Security; $b = [Security.Cryptography.ProtectedData]::Protect([byte[]](1,2,3), $null, 'CurrentUser'); [Security.Cryptography.ProtectedData]::Unprotect($b, $null, 'CurrentUser') -join ','` | `1,2,3` |
| P6 | `. "$engine\TestVm.Common.ps1"; . "$engine\TestVm.Credential.ps1"; $s = ConvertFrom-Json -InputObject (Get-Content "$env:LOCALAPPDATA\Vilya\Lab\lab-slots.json" -Raw); $v = $s.slots[<index of a slot that is Running>]; Invoke-Command -VMId $v.vm_id -Credential (Get-TestVmCredentialFile "$env:LOCALAPPDATA\Vilya\Lab\credentials\$env:COMPUTERNAME-$($v.vm_id).bin" $s.guest_user $v.vm_id) -ScriptBlock { 'guest login passed' }` | The command returns. With no slot that is `Running`, do this line as the first line of the attended cycle. |
| P7 | `powershell -NoProfile -File "$engine\Test-TestVmLease.ps1"` | `PASS` |
| P8 | Done in the visit, with the two accounts | `in use`, not `access denied` |
| P9 | `powershell -NoProfile -File "$engine\Get-TestVmReservation.ps1" -VmId <VM ID>`, after a lease write by the operator | The lease is read. |
| P10 | `powershell -NoProfile -File "$engine\Invoke-LabTest.ps1" -Slot <slot> -CheckOnly` | No problem |
| P11 | `. "$engine\TestVm.Runner.ps1"; $f = "$env:ProgramData\VilyaLabProbe"; $before = (Get-Acl $f).Sddl; Write-TestVmLease "$f\probe.lease.json" @{ version = 1; host_id = $env:COMPUTERNAME; generation = 2; state = 'Available' }; (Get-Acl $f).Sddl -eq $before` | `True`: the write passes, and the access list does not change. |

If P8 or P11 fails, stop and report on the issue. If P5 or P6 fails because of the credential, or P3 or P6 fails for a reason that is not a code gate, stop and report. Add no agent login and no password logon.
After P11 passes, the operator removes the probe folder: `Remove-Item -Recurse "$env:ProgramData\VilyaLabProbe"`.

## Settings of your lab

The engine reads one file on the lab computer, next to the guest credentials:

```text
%LOCALAPPDATA%\Vilya\Lab\lab-slots.json
```

The file is for one computer and one Windows identity. An update of the skills does not touch it.

### Make the file

1. Copy the example to the settings place:

   ```powershell
   New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\Vilya\Lab" | Out-Null; Copy-Item "$engine/lab-slots.example.json" "$env:LOCALAPPDATA\Vilya\Lab\lab-slots.json"
   ```

2. Replace each example value with the value of your lab:

   | Key | Where the value comes from |
   | --- | --- |
   | `host_id` | `$env:COMPUTERNAME` on the lab computer |
   | `guest_user` | The guest administrator account of your lab VMs. The run entries use `lab-admin`. |
   | `free_space_minimum_gb` | `reserve` and `return`, in GB. The lowest permitted values are 40 and 10. |
   | `network.switch_name` | Optional, for each slot: the name of a switch that exists, from `Get-VMSwitch`. Without the key `network` the slot has no network. Delete the key of the example from a slot that has no network. |
   | `internet_probe_targets` | Public addresses as `IPv4 address:port`. Necessary when a slot has the key `network`. See [Networked run](#networked-run). |
   | `slot` | Your two-digit number for the slot. Each number is in the file one time. |
   | `vm_id`, `vm_name` | `Get-VM \| Select-Object Id,Name` |
   | `baseline_checkpoint_id`, `baseline_checkpoint_name` | `Get-VMSnapshot -VMName <vm_name> \| Select-Object Id,Name` |
   | `guest_computer_name` | The computer name inside the guest, or `null` to record it without a check |

3. Run the read-only slot check. Each slot must pass:

   ```powershell
   & "$engine/Test-TestVmLabSlots.ps1"
   ```

4. Put the record of the change on the owning issue. This output has slot numbers, with no ID and no name:

   ```powershell
   & "$engine/Test-TestVmLabSlots.ps1" -Record
   ```

### Who changes the file

Only the operator changes the settings file, or a lab session in a turn where the operator is present and named the change.
A worker or a chip never writes it. A worker that finds a wrong entry stops and reports on the owning issue.
No second person reads the values before they are used. This rule replaces that reading.

### The slot check and its record

The slot check confirms each VM, its name, its baseline checkpoint and the checkpoint name with Hyper-V.
It does not confirm the guest user, the free-space minimums, the switch or the probe targets. The `-Record` output gives the minimums and says if the guest user is set.
When each slot passes, it writes `lab-slots.checked.json` next to the settings file: the SHA-256 of the settings file, the computer name and the UTC time.
A check that fails writes no record and keeps the earlier record. The file is checked as a whole: one wrong entry stops new work on each slot.

| Entry | Compares the file with the record |
| --- | --- |
| `Reserve-TestVm.ps1`, `Invoke-TestVm.ps1`, `Checkpoint-TestVm.ps1`, `Reset-LabSlot.ps1` | Yes, before a lease write and a VM action |
| `Invoke-LabTest.ps1` | Yes, before any UAC prompt and before the reservation. `-CheckOnly` reports it as a problem. |
| `Invoke-TestVmSession.ps1` | Yes, one time, before the reservation. `-PreflightOnly` and the session's own return do not compare. |
| `Complete-TestVmReservation.ps1`, `Resume-TestVmReturn.ps1` | No. The VM and the baseline are those that the lease recorded at `Reserve`, and a different pair is refused. |
| `Get-TestVmReservation.ps1`, `Reconcile-TestVmReservation.ps1`, the slot check | No. They only read the lease and the host. |

Each return records the SHA-256 of the settings file that it used, and says if it is not the checked file.
The record is in the lease field `lab_settings_at_return` and in `lab-settings-return-<UTC>.json` in the artifacts folder. A frozen export gets no new file.
A return still reads the free-space minimum and, for the standard verifier, the slot values. A file that is absent or wrong stops the caller when it builds the verifier.

### Messages

| The file | The entry says |
| --- | --- |
| Absent | The path, and to copy `lab-slots.example.json` there. The slot check prints `SKIP no lab settings on this computer` and exits 0. |
| Not JSON, a required key absent, an ID that is not a GUID, a slot number two times | The key or the slot, and the path |
| A different `host_id` | Both computer names. The slot check skips with exit 0. |
| The example values | `These are the example values` |
| A free-space value below the lowest permitted value | The lowest permitted value |
| A `network` key that is not an object with one text value `switch_name`, or a wrong or absent `internet_probe_targets` | The key, the slot and the path |
| Not the file that passed the slot check | To run the slot check |

### Fixed names of the engine

The guest run folder `C:\ProgramData\NaryaTestRuns`, the lock `Global\NaryaTestVm-<VMId>` and the lease folder `%ProgramData%\NaryaTestVm` are fixed names of the engine with a historical origin. They are not settings.
The default VM name and name prefix of the run entry, `narya-test-windows11` and `narya-test-`, are parameters. Give the values of your lab.

### Which entry to use

There is one engine, two documented cycle entries and one operator-only reset entry. Each cycle needs one Windows PowerShell 5.1 session with the host right for the complete cycle.
Each cycle entry has a maximum artifacts path length: 138 characters for a session plan and 148 for the canonical entries. See Artifacts path limit.

| Cycle | Entry | Verifier |
| --- | --- | --- |
| Product scenario run with a protected, independently approved plan | `Invoke-TestVmSession.ps1` (see One finite host session) | Private hash-pinned `VerifierPath` script |
| Attended baseline or maintenance cycle | The canonical entries below, in one session. Its one-command form is `Invoke-LabTest.ps1` (see the lab runbook `docs/lab/RUNBOOK.md`) | Standard baseline verifier for each slot of the lab settings |
| Operator reset of a slot that is `Blocked`, stuck in `Reserved` or holds leftover checkpoints (operator only, never a worker) | `Reset-LabSlot.ps1 -Slot <slot>` (see Operator reset) | Standard baseline verifier for each slot of the lab settings |

### Networked run

A slot has no network by default. A networked run reaches the lab hosts that the operator's switch permits, and has no path to the internet (#436).

**What you need.** The operator makes the switch and its routes; the engine creates, changes and removes no switch. The slot has the key `network` with `switch_name`, the file has `internet_probe_targets`, and the VM has exactly one network adapter. The baseline checkpoint holds that adapter with no switch: a restore of a baseline with a connected adapter connects the slot again, so the slot check fails for it.

**Approval.** Each networked run needs the operator's approval. The ask names the lab hosts that the run reaches and the data that it changes there. The operator approves it by starting the lab session ([lab session rule](../../references/lab-session.md)). A rollback does not undo writes outside the guest: the product cleans up.

**Request.** A run is networked only when it asks:

| Entry | Request |
| --- | --- |
| `Invoke-TestVm.ps1` | `-NetworkRequest <link to the operator ask>` |
| `Invoke-TestVmSession.ps1` | The optional plan block `"network": { "request": "<link to the operator ask>" }` |

`Invoke-LabTest.ps1` has no request option: its run has no network.
Without a request, the engine does not connect the adapter, also on a slot with the key. The engine records the link in the evidence and does not read it.
A request on a slot without the key, or with settings that did not pass the slot check, is refused. The refusal changes no VM and no lease.

A networked session plan needs more time: `ScenarioPhaseTimeoutSeconds` is at least the scenario ceiling + 7 × operation + 2 × boot, and `ReturnTimeoutSeconds` is more than 6 × operation. Each return has two disconnects, so `ReturnTimeoutSeconds` is more than 6 × operation for each session plan, also with no `network` block.

**Order in the run.** After the guest is staged and before the scenario:

1. The switch with that name must be exactly one, of type `Internal` or `Private`.
2. The VM must have exactly one network adapter.
3. The lease records `network_connected` with the switch name. Then the engine connects the adapter.
4. The no-internet probe runs in the guest. It waits up to 30 seconds for an adapter that is `Up` with an IPv4 address that is not link-local. Then it tries a TCP connection to each probe target, for 3 seconds at most. Each attempt must fail.

A failure stops the run before the scenario, and the engine disconnects the adapter. The failure code in `run.json` is `NetworkSwitchAbsent`, `NetworkSwitchExternal`, `NetworkAdapterCount`, `NetworkGuestNotReady`, `NetworkInternetReachable` or `NetworkProbeInvalid`. The `Network` field of `run.json` holds the request, the switch name and the result of each target. The checked return then returns the slot.

**Limit of the probe.** It tests the named IPv4 targets at one moment. It is not a proof for each address, and it does not test IPv6. A target that refuses the connection counts as `no connection`. A private, loopback, link-local or multicast target is refused at load. The routes are the operator's. The probe does not test that a lab host is reachable: the scenario of the product shows that.

**Disconnect.** After a successful probe the adapter stays connected until the return. Each return disconnects each adapter of the VM: `Complete`, `Resume`, both session returns and the operator reset, with or without a record of a connection. A return disconnects before the guest export and again after `Restore`. A `BeforeAndAfter` run disconnects after its own restore. A later run of the same lease without a request disconnects before its scenario.
A run that ends `Blocked` disconnects the adapter. If that fails, or a return is refused before it starts, the adapter stays connected until a recovery return or the operator reset.
The standard verifier then checks `NetworkDisconnected`: a slot with a connected adapter does not become `Available`. A product's own verifier does not need this check, because the disconnect step itself fails when an adapter stays connected.

### Artifacts path limit

Each entry refuses an artifacts path that is too long for the engine's own evidence names ([#427](https://github.com/jerrodtuck/vilya/issues/427)).
The refusal comes before a lock, a lease write and a VM action. The lease keeps its state.

| Path | Limit | Where the engine checks it |
| --- | --- | --- |
| Session plan `ArtifactsPath` | 138 characters | `Invoke-TestVmSession.ps1`, at plan admission and before the reservation |
| `ArtifactsPath` of `Invoke-TestVm.ps1`; Context `ArtifactsPath` of `Complete-TestVmReservation.ps1` and `Resume-TestVmReturn.ps1` | 148 characters | Each of these entries, at its first checks |

- The engine measures the full path without a last backslash. The message gives the measured length and the limit. It does not give the path.
- A path with the `\\?\` or `\\.\` prefix is refused.
- `Invoke-LabTest.ps1` checks the 148 limit before any UAC prompt and before Reserve.
- The limits are fixed. They do not change when the `LongPathsEnabled` host setting is 1. Thus plain tools can open the evidence on each host.
- Reason: Windows accepts a plain file path of 259 characters. The host-evidence export of a return adds 111 characters below the context path. A session adds `\preflight` (10 characters) for that return.
- `Reserve-TestVm.ps1` has no artifacts path. After a refused direct entry, the lease is unchanged. Call the entry again with a shorter path. A refused Resume does not consume its recovery record.
- Put the files of a run in `local/lab/<run>/` of the main clone. If a path is too long for the lab, stop and report it.
- If you are a worker in an isolated worktree, do not start a run; ask on the issue. A session in the main clone runs the lab.
- The guest decides the names below `results`, and the engine does not check them. A name that does not fit can still fail the export and block the slot.
- Room below `results` at the session limit: 99 characters for a file path and 87 for a folder path. The session's `first-export` copy sets these numbers.
- Room below `results` at the direct limit of 148: 102 characters for a file path and 90 for a folder path. These two numbers are arithmetic and are not tested.
- A run that started before this check can have a longer path in its Dirty journal. The Resume modes `RecoverExistingGuestFromOff` and `ExistingVerifiedExport` bind that path, so Resume refuses such a run. Use the operator reset for it.

### Attended cycle with the canonical entries

```powershell
$grant = & "$engine/Reserve-TestVm.ps1" -VmId $vmId -BaselineCheckpointId $baselineId -OwnerRepo $repo -Issue $issue -Session $session -Run $run -ExpiresUtc $expiry
& "$engine/Get-TestVmReservation.ps1" -VmId $vmId
# Keep grant.Token local. Do not paste it in chat, board fields or command transcripts.
. "$engine/TestVm.Common.ps1"; . "$engine/TestVm.Transport.ps1"; . "$engine/TestVm.Runner.ps1"; . "$engine/TestVm.BaselineVerifier.ps1"
$approvedVerifier = New-TestVmStandardBaselineVerifier -VmId $vmId   # a slot of the lab settings; see Standard baseline verifier
& "$engine/Checkpoint-TestVm.ps1" -VmId $vmId -BaselineCheckpointId $baselineId -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -RunCheckpointName $runCheckpoint
# Start the guest under the grant. Invoke refuses a guest that is not Running at its credential preflight.
$credential = Get-TestVmCredentialFile (Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$vmId.bin") 'lab-admin' $vmId
$startContext = @{ VmId=$vmId; VmName=$vmName; CheckpointId=$baselineId; CheckpointName=$baselineName; Credential=$credential; ReservationPath=$grant.ReservationPath; Token=$grant.Token; Generation=$grant.Generation }
Invoke-TestVmOperation -Action Ready -Context $startContext -TimeoutSeconds 600 | Out-Null
# $namePrefix is the name prefix of your lab VMs. The default prefix narya-test- refuses a different name.
& "$engine/Invoke-TestVm.ps1" @scenarioParameters -NamePrefix $namePrefix -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -VerifyBaseline $approvedVerifier
& "$engine/Complete-TestVmReservation.ps1" -VmId $vmId -BaselineCheckpointId $baselineId -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -Context $returnContext -VerifyBaseline $approvedVerifier
```

The start step uses the same grant-bound `Ready` operation that Complete uses. It starts the guest and waits for its heartbeat.
`Complete-TestVmReservation.ps1` leaves the guest Running at the approved baseline, because its Ready step starts the guest before Verify.
Do not stop the guest after release. A stop after release has no grant.
A guest with a Windows evaluation image shuts itself down about 60 minutes after it boots, so a scenario and its return must end within about 55 minutes of the last boot (#424 comment 7902408180). `Invoke-LabTest.ps1` refuses a `-ScenarioTimeoutSeconds` above 3000.

The attended default ResetPolicy is Before: Complete owns checked final return. Explicit BeforeAndAfter remains compatible but may remove guest evidence before a later Complete; do not use it for an attended return.
The existing runner parameters supply ScenarioPath, PayloadPath, CheckpointName, exact VmName/VmId, Credential, ArtifactsPath and GuestOnly.
Return Context binds the same VmId, VmName, CheckpointId, CheckpointName, Credential, GuestRoot and ArtifactsPath used by that run.
ArtifactsPath can have 148 characters at most. Invoke and Complete refuse a longer path before any change; see Artifacts path limit.
Preserve GuestRoot and context with the owning run, not in public board output.
The approved verifier is a trusted product/fixture scriptblock accepting Context and returning exactly one Boolean.
It must independently check restored guest inventory, readiness and disk-chain/baseline identity. A constant true verifier is only a fake-test fixture.
For each slot of the lab settings, the standard verifier below is the default. Export, restore or false/uncertain verifier leaves ownership blocked.
The engine runs the verifier in a bounded child job. Retain its independent evidence; source tests do not establish live restoration.
Reconcile is read-only: it reports current ownership without force release or takeover.

### Run checkpoints

Each run checkpoint takes about 17–22 GB. Before #424 the return kept every run checkpoint, and on 2026-12-21 drive C: filled up. The checked return now removes the run checkpoints that its own run made (#424, #410 item 4).

**Record.** `Checkpoint-TestVm.ps1` creates the checkpoint, reads it back (with a fresh VM object until Hyper-V lists it, at most 30 s) and adds its ID, name and disk paths to the lease field `run_checkpoints`, in creation order. A failed record write is a failed checkpoint step; its error names the checkpoint ID.
The session path uses the same entry, so a session run checkpoint is recorded too. A checkpoint made by a direct Hyper-V call has no record, and the return never removes it.

**Return order.** Disconnect, Export, Restore, Disconnect, Ready, Verify, then the removal, then Verify again, then the Clean journal and the Available lease.
The removal runs only after the first verification passes. It takes the recorded checkpoints newest first. A lease with no record (for example, a lease written before #424) has no removal, and its return is unchanged.

**Checks.** The removal runs inside the bounded Hyper-V job. It removes a recorded checkpoint only when all of these are true:
- One checkpoint on the VM has the recorded ID, it has the recorded name, and no other checkpoint has that name.
- It is not the baseline checkpoint of the grant.
- It is not the current parent of the VM.
- It has no child checkpoint.

These checks mean that the checkpoint is a leaf of the tree, so Hyper-V deletes its disk files and needs no merge. A checkpoint that fails a check is retained: the return records it, with its reason, in the lease field `retained_checkpoints` and in the receipt, and then continues. No guarded entry of a cycle removes a retained checkpoint. The operator reset removes each checkpoint below the baseline (see Operator reset).
The transport action `RemoveRunCheckpoint` refuses to run outside a checked return (Context `ReturnOnly` and lease `Returning`), and it refuses a checkpoint that the lease does not record.

**Wait.** After the removal call, a bounded loop waits until the checkpoint is not listed, its disk files are gone and the VM reports no merge. A reported merge is recorded as `merge_observed`.
A removal error, a wait timeout or a failed second verification leaves the lease `Blocked`. The record stays in the lease, so a later recovery return tries again. A recorded checkpoint that is already absent counts as removed (`Absent`) only after the same wait: its recorded disk files are gone and no merge is reported.

**Evidence.** Each return with a record writes `run-checkpoint-removal-<UTC>.json` into Context.ArtifactsPath, also after a failure (`completed` false). It lists each checkpoint with its disposition (`Removed`, `Absent` or `Retained`), reason, `merge_observed` and the elapsed time. The lease field `run_checkpoint_outcomes` holds the same list. Neither holds a token.
Do not delete run checkpoints by hand under a grant.

### Free-space gate

A run checkpoint and a full run each need space. Reserve and each checked return measure the free space of each volume that holds a disk file of the VM (current disks, checkpoint disks and their parents), and use the smallest value.
- Reserve refuses below the reserve minimum. It writes no lease.
- Each return refuses below the return minimum, before it writes `Returning`. The lease keeps its state, so the caller can free space and call again. This covers `Complete-TestVmReservation.ps1`, `Resume-TestVmReturn.ps1` (before the renewal, so the recovery record is not consumed) and both session returns.
- A refusal names the volume, the measured free space and the minimum. A passed gate returns the measured value, and the lease records it in `free_space_at_reserve` and `free_space_at_return`.

The lab settings can hold higher minimums in `free_space_minimum_gb` (`reserve`, `return`), in GB of 2^30 bytes. Without a value the code defaults apply: 40 GB for Reserve and 10 GB for a return.
The defaults are also the lowest permitted values. A lower or invalid value, or an unknown key, refuses the call.
The measurement is one function, `Get-TestVmFreeSpace`, which the fake-boundary tests replace. A measurement that fails also refuses the call.

### Guest clock

A guest clock can differ from the host clock. A difference of about 1 hour was seen (#402 comment 7880632020).
Engine ordering, lease expiry and evidence chronology use host times only. Do not use guest time to order scenario evidence.
A repair needs a VM setting or guest change, which changes the slot or its baseline. It is not authorized (#410 item 8).

### Standard baseline verifier

`TestVm.BaselineVerifier.ps1` supplies the standard verifier for the slots of the lab settings.
A project supplies only its scenario and its run's `ArtifactsPath`. It does not write a verifier.
`New-TestVmStandardBaselineVerifier -VmId <slot VM ID>` returns the scriptblock for `-VerifyBaseline`.
It refuses a VM that is not in the lab settings.
The engine sends the scriptblock to its job as text, so the expected values are frozen into it as checked literals.

The verifier returns `$true` only when all of these checks pass, in this order:

| Check | What it reads |
| --- | --- |
| Context | Host name, and Context VmId, VmName, CheckpointId and CheckpointName match the slot entry. |
| VmIdentity | `Get-VM -Id` returns the expected VM ID and name. |
| BaselineParent | The approved baseline checkpoint exists with its name, and it is the VM's current parent checkpoint. |
| NetworkDisconnected | No network adapter of the VM, and no adapter of the baseline checkpoint, has a switch. It applies to each slot, also to a slot without the key `network`. |
| DiskChain | Each attached disk is a child of the baseline checkpoint's disk at the same controller slot. `Get-VHD` walks each chain to a non-differencing root, and `Test-VHD` passes for every link. |
| Running, Heartbeat | The VM is Running. Its heartbeat becomes `OkApplicationsHealthy` or `OkApplicationsUnknown` within 60 seconds. |
| GuestLogin | PowerShell Direct login as `lab-admin` with the protected per-VM DPAPI binding. It uses `Context.CredentialPath` if set, else the default binding path. It does not use a caller credential. |
| GuestRootContext, GuestInventory, GuestAdmin | Context.GuestRoot is a run folder under `C:\ProgramData\NaryaTestRuns`. One read-only guest probe runs as `lab-admin`, a guest administrator. |
| GuestComputerName | The guest computer name matches the slot entry. A null entry is not pinned: the check records the observed name and passes. |
| GuestRootAbsent | The run's GuestRoot is gone after the restore. |

A failed check, an exception or a missing evidence folder returns `$false`. The engine timeout also applies.
The verifier writes `baseline-verification-<UTC>.json` into Context.ArtifactsPath. It records each check, its result, the failed check and the exception class.
It records no password, token or exception text.

The lab settings hold the expected values: host, guest user, VM ID and name, approved baseline checkpoint ID and name, and guest computer name.
Change them only after a new approved baseline, as [Who changes the file](#who-changes-the-file) says. Then run the slot check.
Slot identity does not depend on the computer name. The verifier binds VmId, VmName and BaselineCheckpointId (checks VmIdentity and BaselineParent).
The computer name check proves the expected guest image only. Two slots can have the same name.

A product that needs more checks can still pass its own reviewed verifier. It must meet the same contract.
Its verifier can dot-source `TestVm.BaselineVerifier.ps1`, call `Test-TestVmStandardBaseline` first and then add its own checks.
The session entry (`Invoke-TestVmSession.ps1`) still takes a private, hash-pinned `VerifierPath` script. This verifier does not change that entry.

For guest access, dot-source TestVm.Credential.ps1 and call Register-TestVmCredential with Path and ExpectedUserName.
A configured path can be %LOCALAPPDATA%/Vilya/Lab/credentials/<host>-<VMGUID>.bin.
Only explicit approved initial setup calls Register-TestVmCredential with exact VmId. Enrollment prompts locally through Get-Credential for the Windows account password, not PIN. It saves CurrentUser DPAPI data under private ACLs.
No password belongs in chat. Enrollment does not grant authority or test authentication.

## Migration and consumer boundary

Generic source migrated deliberately from Anor PR838 remote ea2f59e8144611cc4cd75c66771f530d5e436e70 and local 2ead4ef9691befac7d21f35d8348a44f197ff124.
Invoke/Runner/Transport retain bounded jobs, progress, export-first evidence and guest child isolation.
Credential retains DPAPI and private ACL persistence. Guest retains generic process observation, not product log markers, services or environment policy.
Common retains literal-name and host right guards. New/Remove and direct Reset fail closed; run checkpoint creation cannot replace a baseline.
Product scenarios and product diagnostics remain in Anor. Its existing commands remain available independently and have not been adopted or modified here.
Product owners must replace generic legacy entries with thin forwarders resolving this complete installed revision and passing grants unchanged.
Forwarders must stop if the canonical folder or capability is missing. They must not preserve a direct legacy mutation fallback.

Local fake tests: powershell -NoProfile -File Test-TestVmRunner.ps1 and Test-TestVmLease.ps1.
Test-TestVmRunCheckpoint.ps1 checks the run checkpoint record, the removal at the checked return (order, checks, wait, retained and absent checkpoints, recovery) and the free-space gate with fake Hyper-V commands. It uses no VM. Each suite that reserves or returns replaces `Get-TestVmFreeSpace` with an ample fake value.
Test-TestVmLabTest.ps1 checks `Invoke-LabTest.ps1` with `LabTest.Cycle.ps1` (the one-command attended cycle and its run folder) with fake engine entries. It uses no VM and no elevation.
Test-TestVmInstallerExample.ps1 checks the installer example `examples/installer/scenario.ps1` with fake installers. It uses no VM.
Test-TestVmHostRight.ps1 checks which caller each host check accepts, with a replaced token function and fake Hyper-V commands. It uses no VM and no elevation.
Test-TestVmScenarioEntry.ps1 checks that the scenario step passes the selected entry (scenario.ps1 or continuation.ps1) to the guest. It runs locally and uses no VM.
Test-TestVmBaselineVerifier.ps1 checks the standard verifier with fake Hyper-V and guest calls. Test-TestVmLabSlots.ps1 is the read-only host check of the lab settings. Test-TestVmLabSettings.ps1 checks the settings messages, the compare, the record output and the return with fake Hyper-V commands and a temporary folder.
They never load Hyper-V transport for the fake lifecycle. Live two-slot acceptance remains #402, #224 parked, #360 deferred.

Normal Invoke-TestVm reads the per-VM CurrentUser DPAPI file without prompting when Credential is omitted. Use guest-local lab-admin; Cyg setup owns pair-unique password and 1Password recovery. Missing/unreadable or mismatched data fails with an explicit enrollment recovery step. The vault is outside normal runs. Both VM IDs require their own bound enrollment file under the actual runner identity.

For approved initial pair setup, Register-TestVmPairCredential -VmIds <01GUID>,<02GUID> prompts once and stores two separately bound protected files. Existing enrollment is never overwritten automatically. Cyg owns guest account creation and verifying that the account survives baseline restore.

### File provenance and deliberate adaptations

All migrated files were inspected at local source 2ead4ef9691befac7d21f35d8348a44f197ff124 against remote ea2f59e8144611cc4cd75c66771f530d5e436e70.
- Invoke-TestVm.ps1: preserve caller/scenario interface; add bound grant, unattended credential path and baseline verifier; attended default Before.
- TestVm.Runner.ps1: preserve lifecycle evidence/progress; reject abandonment, check durable grant, require bounded independent post-restore verification.
- TestVm.Transport.ps1: preserve bounded jobs/export-first recovery; validate grants under the caller-owned mutex before mutating jobs; child never reacquires it.
- TestVm.Progress.ps1: preserve sanitized error codes and phase/deadline evidence.
- TestVm.Guest.ps1: preserve isolated scenario child and process observation; remove product markers, services and environment policy.
- TestVm.Credential.ps1: preserve CurrentUser DPAPI/private ACLs; add exact per-VM binding and explicit pair setup; normal reads never enroll.
- TestVm.Common.ps1: retain literal-name and host right guards; exclude provisioning defaults and product recipes.
- Test-TestVmRunner.ps1: retain 27 generic lifecycle/timeout/export regressions; exclude product scenario/diagnostic checks; supply explicit test grants.
- Checkpoint-TestVm.ps1: replace baseline-replacement behavior with grant-bound new run checkpoint only.
- Reset/New/Remove-TestVm.ps1: keep recognizable legacy names but refuse bypass/provisioning/deletion.
- TestVm.Lease.ps1 and Reserve/Get/Complete/Reconcile entry scripts plus Test-TestVmLease.ps1: new Vilya-owned durable lease policy and focused fake-boundary checks.

No Anor history was adopted or mutated; product scenarios remain outside this folder.

## Operator reset

`Reset-LabSlot.ps1` returns one lab slot on this host to its verified baseline (#429). It is the operator's usual path for a slot that ends `Blocked`, stays `Reserved` after a broken cycle, or holds checkpoints below its baseline.
The operator being at the keyboard and approving UAC is the approval. No recovery record, hash pin or worker session is necessary.

```powershell
# Operator only, at an interactive elevated Windows PowerShell console (powershell.exe, not ISE):
& "$engine/Reset-LabSlot.ps1" -Slot <slot>
& "$engine/Reset-LabSlot.ps1" -Slot <slot> -Force   # only for an unexpired Reserved lease or an unreadable lease file
```

**Who runs it.** Only the operator runs it, directly at the prompt. A session plan, a scenario and a worker script never call it. A worker never runs it or puts it in a brief.
Before any read of the lease or the VM, the command refuses in each of these cases, and the refusal changes nothing:
- The process is not elevated.
- The host is not interactive: the Windows session is not interactive, the host is not the console (`ConsoleHost`), PowerShell started with `-NonInteractive`, or standard input is redirected. Session processes start with `-NonInteractive`.
- A script calls it: a script frame other than `Reset-LabSlot.ps1` and `TestVm.SlotReset.ps1` is on the PowerShell call stack.

**Checks before the first change.** Each refusal changes nothing:
- The lab settings pass the checks of [Messages](#messages), and they are the file that last passed the slot check on this computer.
- The slot is in the lab settings.
- The protected guest credential of the VM loads. The reset asks for no password.
- No live process holds the VM lock (`Global\NaryaTestVm-<VMId>`). `-Force` does not override a live holder. An abandoned lock, left by a process that ended, is accepted and recorded.
- An unexpired `Reserved` lease needs `-Force`. The refusal prints the owner, the issue and the expiry. `-Force` ends that cycle: its next engine call fails at the grant check.
- An unreadable lease file needs `-Force`. The reset then copies the old file, with any token value removed, to its log folder, and starts at generation 1.
- The VM with the recorded ID has the recorded name. The baseline checkpoint with the recorded ID has the recorded name.

**What it prints first.** The lease state, generation, owner, issue, session, run and expiry; the journal state (a `Dirty` journal means guest results that no one exported); the VM state and current parent; each checkpoint that it deletes; and each checkpoint that it keeps, with the reason. It asks no question.

**The reset, under the VM lock.**
1. It writes the lease as its own return-only grant (`Returning`, `grant_scope` `ReturnOnly`) with the old generation plus 1 and a new token. This ends each older grant. The lease records the checkpoints below the baseline in `run_checkpoints`, so the existing removal action accepts them.
2. `Restore` restores the recorded baseline. It turns the VM off first.
3. The existing removal (see Run checkpoints) deletes each checkpoint below the baseline, a child before its parent, with all its checks. The baseline and its ancestors, such as `clean-windows`, stay. A checkpoint that is not below the baseline (a side branch) also stays. A checkpoint that a removal check retains is printed with its reason, and the reset continues.
4. Each network adapter is disconnected (see Networked run). Then `Ready` starts the VM.
5. The standard baseline verifier runs once, with an engine-made placeholder GuestRoot. Its evidence goes into the log folder.
6. Pass: the Clean journal, then the `Available` lease with an empty token. Exit code 0.

A failed step writes the lease `Blocked` with an empty token, prints the failed step (and the failed verifier check), and exits 1. Run the command again; there is no attempt limit. The free-space gate does not stop a reset, because a reset frees space.

**Result and log.** The command prints the lease state, generation, journal, VM state and the checkpoint list after the reset. Each run that passes the checks has one folder, `%LOCALAPPDATA%\Vilya\Lab\resets\<slot>-<UTC>`, with `reset.json` (the state before, the deleted and kept checkpoints, each step, each removal result, the verifier result and the state after), the removal receipt and the verifier evidence. No token, password or credential data goes into the log or the output.

**Status.** The lease field `last_operator_reset` holds the start and end time, the result (`Released` or `Blocked`), the ended lease (state, generation, owner, issue, session, run, expiry), the `-Force` value, whether the lock was abandoned, the new generation, the failed step and the log path. `Get-TestVmReservation` and `Reconcile-TestVmReservation` return it, and Reserve copies it into each later lease.
When a worker's grant fails and the status shows `last_operator_reset` with `ended.generation` equal to the worker's own generation, an operator reset ended that grant. The worker stops and reports. It starts no recovery work.

**What it discards.** Guest results that no one exported are lost. When they are important, use a checked-return recovery mode (below) before the reset. The rule "never edit or release a lease file by hand" stays; this command is the one supported release outside the checked return.

Reset source check: `powershell -NoProfile -File Test-TestVmSlotReset.ps1`. It uses fake Hyper-V commands and needs no VM and no elevation.

## Explicit checked-return recovery

For a slot on this host, the operator reset above is the usual path. The recovery modes below stay for a return whose guest evidence must be kept.

`Reconcile-TestVmReservation` remains read-only. `Resume-TestVmReturn.ps1` is an exceptional checked-return entry, not a force unlock.
Its trusted caller must possess actual human-approved recovery for the exact owner, reservation and return action.
The caller independently pins the protected reconciliation path, SHA-256 and authority reference. A file claiming approval or a self-computed hash does not grant authority.
Do not call Resume merely because a PID disappeared, expiry passed or the mutex became available.

Resume requires VmId, BaselineCheckpointId, ReservationPath, Token, Generation, OwnerRepo, Issue, Session, Run, ReconciliationPath, ApprovedRecordHash, ApprovedAuthorityRef, ExpiresUtc, Context and VerifyBaseline. TimeoutSeconds bounds each stage.
The finite renewed expiry cannot exceed the recorded authority expiry or one hour from invocation.
Context ArtifactsPath can have 148 characters at most. Resume refuses a longer path before it reads the record; see Artifacts path limit.
The record must have a protected ACL owned by the actual runner SID, granting access only to that SID, Administrators and SYSTEM. Reparse paths are rejected.
A trusted setup/caller prepares and independently approves the record; the engine does not create recovery authority.

Record schema version 1:

| Fields | Required binding |
| --- | --- |
| version, authority_ref, runner_sid, observer_sid, intent | Version1, independent human-authority reference, actual Windows SID, CheckedReturn |
| host_id, vm_id, baseline_checkpoint_id, generation | Current host and exact lease identities |
| owner_repo, issue, session, run, lease_state | Exact current owner and observed eligible state |
| prior_operation, authority_expires_utc, observed_utc | Identified interrupted operation, finite approval and observation time |
| holder_pid, holder_started_utc, holder_state, termination_evidence | Exact prior process identity and independently observed termination evidence; Terminated only |
| guest_state, journal_hash | Current inspected guest state and exact dirty-journal SHA-256, or Absent if absent |
| artifacts_path, evidence_path, evidence_hash | Exact return artifacts directory and preserved observed evidence file/hash |

No lease token belongs in the record. The token is supplied privately and matched under the VM mutex.
A live or reused holder PID, Unknown/ambiguous observations, changed journal/evidence/guest state or consumed record stops without renewing ownership.
An absent process is accepted only alongside the trusted caller's explicit termination observation and authority; absence itself proves nothing.
Ordinary recovery accepts Blocked, expired Reserved and explicitly interrupted Returning. The independently authorized PreStaging mode below also permits an unexpired owned Reserved grant.
The same token/generation becomes ReturnOnly. This scope denies scenarios and checkpoints while permitting the checked Export/Restore/Ready/Verify return.
The helper runs under the existing single mutex; transport children never acquire it.
Successful verified return publishes Available. Failed export, verifier or timeout retains Blocked ownership and consumes that record; fresh reconciliation and authority are required for another attempt.
An Available lease can keep recovery fields such as `grant_scope` `ReturnOnly` and `recovery_record_hash`. Reserve writes a new record without them (#412).
Normal healthy returns and independent runtime owners must keep their executing source pin. Adopt a new recovery pin serially, with no overlapping allocation or silent hot swap.

Recovery source check: `powershell -NoProfile -File Test-TestVmRecovery.ps1`. Its authority references are disposable test fixtures, not real recovery approvals.

### Checked return before guest staging

Only an independently approved Resume reconciliation record can select `return_mode=PreStaging` and `stage=BeforeStaging`.
This narrow mode permits the current unexpired Reserved grant after all ordinary owner, authority, terminated-holder and exact current Inspect checks pass.
It preserves token/generation and narrows the same grant to ReturnOnly; it does not require waiting for expiry or manually changing state.
Public Context flags cannot activate this mode. Ordinary Complete/guest Export remain unchanged.

Add these protected-record fields:

| Fields | Binding |
| --- | --- |
| return_mode, stage | PreStaging and BeforeStaging |
| preflight_evidence_path/hash | Protected sanitized host preflight observation |
| owned_marker_path | Exact owned guest marker path |
| marker_observation_path/hash | Protected actual owned guest observation, never host-absence inference |
| marker_evidence_path/hash | Required preserved existing marker content when Present |

Preflight JSON has only host_id, vm_id, baseline_checkpoint_id, generation, run, observed_utc, stage, staging_started, exception_class and error_id.
It requires stage BeforeStaging and Boolean staging_started=false, based on actual stage evidence, not missing host paths.
Exception class is RuntimeException, MethodInvocationException, ParameterBindingException, CommandNotFoundException, InvalidOperationException or Other.
Stable error ID is HostPreflightFailure, ParameterBinding, CommandNotFound, MethodInvocation or Unknown. Never copy raw exception text into these fields.
The canonical Invoke entry reports only phase EntryBoundary, allowlisted class and stable code for newly observed entry failures. This does not diagnose historical caller errors.

Marker observation JSON has only the same host_id/vm_id/baseline_checkpoint_id/generation/run/observed_utc identities plus source=OwnedGuestRead, marker_state, marker_path and optional content_sha256.
Its marker_state must be Present or Absent, measured from the actual owned guest. Unknown or host payload/journal absence cannot establish Absent.
For Present, content_sha256 must match the separately protected marker_evidence_hash. Preserve those genuine bytes before restore.
The existing owner must obtain the authorized observation and independently approve the evidence chain; Resume does not create or invent it.

All observations are bounded to 1MB, restricted to the runner SID/Administrators/SYSTEM and revalidated against their approved hashes.
The internal descriptor is constructed only after Resume validates this mode. Export creates a fresh private subdirectory under the exact artifacts path.
It preserves protected source copies and an atomic sanitized receipt with stage, exact owner/grant/VM/baseline, authority reference and marker result.
The receipt explicitly says scenario_ran=false. No GuestRoot is fabricated and no guest Export is skipped on an ordinary run.
Each copy and the final receipt are read back and hash-verified before Restore, Ready and independent verification.
Export/readback failure retains Blocked ownership and preserved partial evidence; it cannot publish Available.

### Return that failed before any GuestRoot

The explicit Resume mode `Unstarted` returns a slot whose session stopped before any GuestRoot or guest staging, and whose own Unstarted return then failed (#425).
Example: a session ended in `PolicyRefusal` at its preflight, then its return failed. The journal stays Clean at the baseline, and the VM can be Off.
It uses host-only protected evidence in the same shape as the session's internal Unstarted return. It needs no running guest, no GuestRoot and no guest marker.
Keep every ordinary protected-record, exact owner/grant/VM/baseline, terminated-holder, journal-hash, evidence-hash, current Inspect and consumed-authority check.
Eligibility is unchanged: Blocked, expired Reserved or interrupted Returning. A healthy unexpired Reserved grant is refused.

The approved record additionally binds:

| Field | Required value |
| --- | --- |
| return_mode, stage | `Unstarted` and `BeforeGuestRoot` |
| unstarted_observation_path, unstarted_observation_hash | Protected host observation of the unstarted stop, and its pinned SHA-256 |
| additional_evidence | Optional. At most 4 entries, each with only `path` and `hash`, for protected files that the export also copies |

The observation has only the fields that the session writes to its `unstarted-observation.json`: version, host_id, vm_id, baseline_checkpoint_id, generation, run, stage, disposition, reason_code, product_evidence_path, product_evidence_hash and observed_utc.
The original session file can thus be the observation, if it passes the custody checks.

The engine checks in this order. The first failure stops before any lease or VM change.
1. The record stage is `BeforeGuestRoot`. The record has no `guest_root` field, no field whose name contains `marker`, and no `boot_*` or `startup_safety_*` field.
2. Context has no GuestRoot. A caller value is refused.
3. The journal `<VMId>.json` exists, its State is Clean and its CheckpointId equals the lease baseline. An absent journal, a Dirty journal and a different baseline are refused.
4. The observation passes the protected-evidence checks: 1 MB or smaller, no reparse path, owner and ACL limited to the runner SID, Administrators and SYSTEM, and its pinned hash.
5. The observation has only the known fields, version 1, and the host, VM, baseline, generation and run of the lease. Its stage is `BeforeGuestRoot`.
6. Its observed_utc is not before the holder boundary and not in the future.
7. Its disposition is `PolicyRefusal` or `PreflightError`. Its reason_code matches `^[A-Za-z][A-Za-z0-9_.-]{0,63}$`.
8. Each added evidence file passes the same protected-evidence checks.

Only then does the same grant become ReturnOnly. The return order is host evidence export, Restore, Ready, Verify.
The host export writes the protected copies and a receipt with `mode` `Unstarted`, `stage` `BeforeGuestRoot`, `scenario_ran` false and `marker_state` `NotCreatedByController`.
Restore turns the VM off if necessary and restores the baseline, so the guest that Ready boots is the baseline.

The standard verifier needs a run-folder GuestRoot for its checks GuestRootContext and GuestRootAbsent. This return has none.
The engine therefore makes a new `C:\ProgramData\NaryaTestRuns\<32-hex>` value and gives it to the verifier in Context.GuestRoot. No run staged that folder.
The receipt names it in `verifier_guest_root`, with `verifier_guest_root_kind` `PlaceholderNeverStaged`.
A failed export, Restore, Ready or verifier retains Blocked ownership and the Clean journal, and consumes the record. Another attempt needs a new record and a new pin.

### Existing staged guest evidence while the VM is Off

The explicit Resume mode `RecoverExistingGuestFromOff` permits one bounded boot solely to retrieve genuine existing evidence.
It is not PreStaging and cannot fabricate a GuestRoot, replay a scenario, log in interactively, start a task, stage again or delete task/helper/ledger artifacts.
Ordinary Complete remains Export, Restore, Ready, Verify. Public Context flags cannot select this recovery mode.

Keep every ordinary protected-record, exact owner/grant/VM/baseline, terminated-holder and current Inspect check.
This mode uses the existing Blocked, expired Reserved or interrupted Returning eligibility. It adds no unexpired Reserved exception.
The approved record additionally binds:

| Field | Required value |
| --- | --- |
| return_mode | RecoverExistingGuestFromOff |
| guest_state | Off, matched by the actual current Inspect |
| guest_root | Original C:/ProgramData/NaryaTestRuns/<32-lowercase-hex-run-id> path, identical to Context.GuestRoot |
| boot_purpose | RetrieveExistingEvidenceOnly |
| boot_authority_ref | Same independently trusted, explicitly boot-scoped human authority as authority_ref |
| startup_safety_path/hash | Protected, independently reviewed startup-safety observation |
| outer_timeout_seconds | Explicit enclosing budget exceeding all seven per-stage ceilings plus actual overhead |

The original Dirty journal must match the GuestRoot leaf as RunId, baseline checkpoint and artifacts path.
No caller may replace or manufacture the journal to satisfy this binding.
Startup-safety JSON binds host_id, vm_id, baseline_checkpoint_id, generation, run, guest_root and authority_ref to the exact current record.
It includes disposition=ApprovedEvidenceRetrievalOnly, observations_ref, observed_utc and Boolean true values for no_interactive_logon, no_boot_triggered_task_replay and no_scenario_execution.
The actual caller/Architect must review startup observations and operator state. Off alone, file self-assertions or task-trigger absence alone do not grant boot authority.
PowerShell Direct evidence access is noninteractive; this mode does not permit an operator desktop login or product re-entry.
Missing/unknown startup evidence or unresolved operator authority stops before boot. Preserve unknown prior product effects rather than re-running them.

Only after validation, the same grant/token/generation becomes ReturnOnly. Under the existing single mutex the internal sequence is:
Ready solely for existing evidence, genuine guest Export, Restore, baseline Ready, independent Verify.
A failed boot or Export retains Blocked ownership and performs no Restore. There is no fallback to fabricated host evidence.
A failed later return also retains Blocked. Only successful genuine export and checked baseline acceptance can publish Available.

Budget all seven waits, identity Inspect, custody checks and real supervisor overhead inside the explicit outer bound and renewed lease/authority.
The outer bound is under one hour, so a per-stage ceiling is at most 514 seconds, and less with real overhead.
Seven 480-second ceilings total 3,360 seconds and leave at most 239 seconds for overhead, with separate authority/lease headroom.
The source rejects an outer bound no greater than seven stage ceilings or a renewed expiry that cannot enclose the declared bound.
An independently reviewed caller must actually enforce its complete supervisor deadline; this declaration is not a watchdog implementation.
Adopt a new executing source pin serially. Never modify a live owner's pinned copy or issue a replacement reservation to evade recovery.

### Verified retained export for an Off, already restored slot

The explicit Resume mode `ExistingVerifiedExport` returns a slot whose genuine host export is already frozen and whose earlier Restore and Ready physically completed.
It does not export again. A guest root that a restore already erased has no results to read.
It reads the frozen export only. It never writes, moves or deletes a member of that export.
Keep every ordinary protected-record, exact owner/grant/VM/baseline, terminated-holder and current Inspect check. Eligibility is unchanged: Blocked, expired Reserved or interrupted Returning.

The approved record additionally binds:

| Field | Required value |
| --- | --- |
| return_mode | ExistingVerifiedExport |
| guest_state | The actual current Inspect state, normally Off |
| guest_root | Original C:/ProgramData/NaryaTestRuns/<32-lowercase-hex-run-id> path, identical to Context.GuestRoot |
| export_reuse_authority_ref | Same independently trusted human authority as authority_ref |
| export_root | The frozen export folder |
| export_manifest_path, export_manifest_hash | Protected version 1 manifest inside export_root, and its pinned SHA-256 |
| export_run_manifest_relative_path | The original run receipt, which must be a manifest member |
| restore_observation_path, restore_observation_hash | Protected observation of the earlier Restore and Ready, and its pinned SHA-256 |

The manifest has Version 1, VmId, SessionId, RunId, GuestRoot, Generation, ObservedUtc and Members[{RelativePath,SHA256,Length}]. SessionId and RunId equal the lease session and run.
The restore observation has VmId, BaselineCheckpointId, Generation, GuestRoot, RestoreObserved=true, ReadyObserved=true, ObservedUtc and VerifierDisposition=FailedOrUnverified.

The engine checks in this order. The first failure stops before any lease or VM change.
1. The reuse authority equals authority_ref, and guest_root equals Context.GuestRoot in the run-folder form.
2. The original Dirty journal binds the GuestRoot leaf as RunId, the baseline checkpoint and the artifacts path.
3. The manifest is inside export_root, protected, and matches its pinned hash and identity.
4. The export root is owned by the current runner SID exactly, has a protected ACL and allows only the runner, SYSTEM and Administrators.
5. Each member has a contained, unique, non-reparse path, the same custody, and its declared length and SHA-256. A missing member stops.
6. The folder holds exactly the members plus the manifest, and the run receipt is a member.
7. The run receipt binds VmId, CheckpointId and GuestRoot, with Export=Succeeded and Diagnostics=Succeeded. The engine parses the receipt from the bytes that passed its member hash, so the receipt must be 1 MB or smaller.
8. The restore observation matches the lease and GuestRoot. Run finish, restore observation and record observation times are in order.

Only then does the same grant become ReturnOnly. The Export step confirms the retained export again in place of a guest export. Restore, Ready and independent Verify follow.
A failed check or a false verifier retains Blocked ownership and the Dirty journal. Only a verified return publishes Available.
The export root owner must equal the runner SID of the recovery session. Read back the owner and ACL before the attempt; do not widen the custody check without a recorded decision.
The runner creates each run's artifacts folder with this custody (#410 item 3), so its later exports can qualify.

### Narrow bounded-creation provenance alternative

The ordinary exact `holder_started_utc` path remains unchanged.
When an independently reviewed operation lacks an exact process creation timestamp, the approved record may use holder_creation_mode=BoundedInterval.
Do not fill holder_started_utc with an estimate or either interval endpoint. A nonempty exact timestamp alongside this mode is rejected.

Bind holder_creation_earliest_utc and holder_creation_latest_utc to holder_creation_audit_path/hash.
The protected audit uses the observed JSON fields Pid, ExactProcessCreationUtc=null, LowerBoundUtc/LowerBoundEvidence, UpperBoundUtc/UpperBoundEvidence, BoundMilliseconds and ArmedReceiptCreationUtc.
The lower observation is the supervisor's pre-child StartedUtc. The upper observation is the exact-PID PowerShell Operational event40961 with the independently recorded event record ID.
The record supplies holder_powershell_event_record_id. Require the audit's read-only/no-raw-command-line observation flags.
Neither observation claims to be process creation itself.

Bind holder_assignment_receipt_path/hash and holder_termination_receipt_path/hash to the original protected Job receipts.
Their ChildPid, MonitorPid, ArmTicks, QpcFrequency and StartedUtc must agree; assignment must be true and terminal ZeroDescendants/JobClosed true.
The creation interval must be ordered before the independently observed assignment receipt time, then termination, then reconciliation observation.
A holder_launch_binding object binds prior_operation, run, vm_id, generation and both assignment_receipt_hash and termination_receipt_hash to this exact approved owner/run record.
The trusted caller must independently review that unique launch mapping and all three protected input hashes. File self-assertions cannot authorize it.
Missing/conflicting provenance or any currently live/reused holder PID stops without boot or ownership change.
The latest creation bound is used only for chronology checks; the engine never emits or stores it as holder_started_utc.
Original Job receipts describe the stopped prior operation, not the new enclosing recovery supervisor. Bind and enforce the new recovery budget separately.

## One finite host session

Use `Invoke-TestVmSession.ps1 -PlanPath <private-version1-plan> -ApprovedPlanHash <independently-approved-SHA256>` from Windows PowerShell 5.1.
Use `-PreflightOnly` first. It parses native syntax/role ABI and validates frozen pins, payload membership, custody, identities and timing without loading credentials, reserving or elevating. A caller with no host right and no Administrators group is refused here.
If current host rights permit, it reads current VM/baseline and availability. Otherwise admission explicitly reports RequiresAuthorizedHostEntry; actual inventory must pass in the one authorized elevated entry before reservation. That report comes only to an Administrator who is not elevated and is not in Hyper-V Administrators.
An approved hash is supplied through the independently trusted caller; hashing arbitrary input does not authorize it.
The finite supervisor requests no elevation for a caller with the host right, and RunAs at most once for the Administrator case above. It creates one private kill-on-close Job and assigns the fixed canonical worker before opening its grant/secret gate.
Owned child operations inherit that session. No service, scheduled task, cached elevation, UAC policy change or unattended guest consent is created.
The generic Native.cs Job mechanism derives from reviewed source SHA 2DFE0B33C5292E9E6155FCA10C5E59793E5D0EFFAD341A5BC8F1CE6356653DC6.
That API has no suspended-create support. The fixed worker instead waits on exact private assignment/PID/controller evidence before any credential read or reserve.

Version1 plan fields:
- HostId, VmId, VmName, BaselineCheckpointId, BaselineCheckpointName, OwnerRepo, Issue, SessionId, RunId.
- NamePrefix is required. It is the literal approved VM name prefix, the name prefix of your lab VMs. Admission applies the runner name guard to VmName and NamePrefix before any inventory or elevation request. The controller passes the same prefix to `Invoke-TestVmRun` unchanged. A version 1 plan without NamePrefix is refused.
- AuthorityRef, ReturnAuthorityRef and GuestConsentAuthorityRef identify separately approved finite actions; host elevation grants no guest approval.
- ArtifactsPath is a new private per-run directory outside PayloadPath. It can have 138 characters at most; admission refuses a longer path before the reservation (see Artifacts path limit). DeadlineUtc is the whole-cycle UTC deadline; ExpiresUtc is the independently approved finite lease expiry after that deadline.
- PreflightTimeoutSeconds, ScenarioTimeoutSeconds, OperationTimeoutSeconds, BootTimeoutSeconds, ReturnTimeoutSeconds and ScenarioPhaseTimeoutSeconds are positive finite ceilings. Native admission rejects an infeasible phase sum. ReturnTimeoutSeconds must exceed four operation ceilings; scenario phase must enclose its runner substeps. A return with a recorded run checkpoint adds one bounded removal step per checkpoint and a second verification, each up to one operation ceiling; admission does not check that sum, so set ReturnTimeoutSeconds above six operation ceilings for one checkpoint (#424).
- SourcePins maps canonical TestVm.*.ps1, TestVm.Session.Native.cs, Invoke-TestVmSession.ps1 and Checkpoint-TestVm.ps1 filenames to SHA256. The set includes TestVm.LabSettings.ps1, TestVm.RetainedExport.ps1, TestVm.FreeSpace.ps1 and TestVm.RunCheckpoint.ps1. Re-pin and re-approve every plan after an engine change.
- PreflightPath/PreflightHash, ScenarioPath/ScenarioHash, VerifierPath/VerifierHash are exact protected role pins. Context-only roles accept solely Context; scenario accepts the existing PayloadPath/ResultsPath/SecretsPath ABI.
- PayloadPath is a private directory. PayloadFiles is the complete array of {Path: relative member, Hash: SHA256}; duplicates, extras and reparse entries are rejected.
- CheckpointName is the unique run checkpoint name; BuildId identifies the frozen build. Optional CredentialPath selects an existing per-VM DPAPI binding; normal reads never enroll or prompt.
- Optional RecoveryAuthorityRef permits one same-controller checked recovery from its own failed Blocked run while Running. It grants no takeover, Off boot, silent expiry renewal or arbitrary action. Absent authority or uncertain state retains unavailable ownership.

Preflight receives Context with VmId, VmName, CheckpointId, CheckpointName, Credential, ArtifactsPath, OwnerRepo, Issue, SessionId, RunId, DeadlineUtc and PhaseDeadlineUtc.
It returns exactly Eligible(Boolean), ReasonCode(stable identifier), ObservedUtc, EvidencePath and EvidenceHash. Evidence is genuine protected sanitized output under its fresh private phase directory.
Policy refusal before GuestRoot performs an already-owned checked Unstarted return: host observation and product evidence are exported before restore/verification. It records PolicyRefusal/reason without inventing RuntimeException, GuestRoot or terminated-holder evidence.
The successful path is reserve, read-only eligibility, unique checkpoint, Invoke with ResetPolicy Never, genuine export and checked return. It does not reset away the eligibility observation before staging.

Optional continuation requires every frozen field ContinuationProbePath/Hash, ContinuationScenarioPath/Hash, MaxContinuationCount=1, RestartDeadlineUtc and ContinuationAttendanceRef.
The continuation file is initially copied and hash-bound as continuation.ps1. The product probe returns exactly Disposition(RestartRequired/Continue/Refuse), ReasonCode, ObservedUtc, EvidencePath and EvidenceHash.
AfterFirstExport+Continue finishes without Execute. RestartRequired starts one finite wait for an actual authorized user restart; the controller never restarts, logs in or loops approval prompts.
AwaitUserRestart+Continue permits one predeclared Execute then Export, with no Stage, checkpoint, second Invoke or placement replay. Product eligibility is advisory; the existing product observer still gates every protected/setup effect.
Malformed/refused/deadline results cause checked return; unknown product effects are not replayed.
Context supplies Stage, genuine GuestRoot/TestExitCode, FirstExportPath (immutable private directory), FirstExportManifestPath and FirstExportManifestHash.
The UTF8 manifest has Version1, VmId, SessionId, RunId, GuestRoot, Generation, ObservedUtc and Members[{RelativePath,SHA256,Length}]. Paths stay contained; actual lengths/hashes and complete inventory are rechecked before probes. FirstExportMembers is only a convenience, never a substitute for readback.
Each probe receives a fresh evidence directory and current phase deadline. Product code alone interprets installer/restart/desktop eligibility; the generic engine claims no PowerShell-Direct interactive-desktop consent.

Canonical-terminal records preserve operation outcome, original sanitized error and exact per-field current-state predicates. One bounded read-only recheck may reconcile stale observation; canonical return is never repeated because a caller predicate failed.
The supervisor rereads the final atomic Finished phase after child exit and validates controller/VM/session/run/PID/QPC bindings instead of cached LastPhase.
Session-terminal separates Canonical from CallerEvidenceError, ZeroDescendants and JobClosed. Success means verified clean canonical terminal plus closed zero-descendant containment; inspect CanonicalOutcome for policy refusal/product failure rather than interpreting it as product-test success.
HostElevationRequests is counted separately from HostPromptObserved=NotMeasured and guest/product decisions. Native tests do not establish actual UAC count or installed live session acceptance.
No board availability projection is performed here; its owner consumes actual terminal evidence and fresh authoritative ownership before publishing.

Focused local checks: Test-TestVmSession.ps1 exercises fake lease/lifecycle boundaries; Test-TestVmSessionAdmission.ps1 exercises actual native preflight rejection and a harmless owned Job child plus the final-phase race. Neither exercises a VM or UAC.
