# Canonical Windows lab engine

Resolve this directory from the complete installed vl-lab folder, not from the product checkout.
Run entries from an elevated Windows PowerShell 5.1 session. Supply exact allocated VM and approved checkpoint GUIDs.
No slot is allocated by installation. Both #402 slots remain Blocked until the provisioning owner grants the finite run.

```powershell
$grant = & "$engine/Reserve-TestVm.ps1" -VmId $vmId -BaselineCheckpointId $baselineId -OwnerRepo $repo -Issue $issue -Session $session -Run $run -ExpiresUtc $expiry
& "$engine/Get-TestVmReservation.ps1" -VmId $vmId
# Keep grant.Token local. Do not paste it in chat, board fields or command transcripts.
& "$engine/Checkpoint-TestVm.ps1" -VmId $vmId -BaselineCheckpointId $baselineId -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -RunCheckpointName $runCheckpoint
& "$engine/Invoke-TestVm.ps1" @scenarioParameters -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -VerifyBaseline $approvedVerifier
& "$engine/Complete-TestVmReservation.ps1" -VmId $vmId -BaselineCheckpointId $baselineId -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -Context $returnContext -VerifyBaseline $approvedVerifier
```

The attended default ResetPolicy is Before: Complete owns checked final return. Explicit BeforeAndAfter remains compatible but may remove guest evidence before a later Complete; do not use it for an attended return.
The existing runner parameters supply ScenarioPath, PayloadPath, CheckpointName, exact VmName/VmId, Credential, ArtifactsPath and GuestOnly.
Return Context binds the same VmId, VmName, CheckpointId, CheckpointName, Credential, GuestRoot and ArtifactsPath used by that run.
Preserve GuestRoot and context with the owning run, not in public board output.
The approved verifier is a trusted product/fixture scriptblock accepting Context and returning exactly one Boolean.
It must independently check restored guest inventory, readiness and disk-chain/baseline identity. A constant true verifier is only a fake-test fixture.
No default live verifier is supplied. Export, restore or false/uncertain verifier leaves ownership blocked.
The engine runs the verifier in a bounded child job. Retain its independent evidence; source tests do not establish live restoration.
Reconcile is read-only: it reports current ownership without force release or takeover.

For guest access, dot-source TestVm.Credential.ps1 and call Register-TestVmCredential with Path and ExpectedUserName.
A configured path can be %LOCALAPPDATA%/Vilya/Lab/credentials/<host>-<VMGUID>.bin.
Only explicit approved initial setup calls Register-TestVmCredential with exact VmId. Enrollment prompts locally through Get-Credential for the Windows account password, not PIN. It saves CurrentUser DPAPI data under private ACLs.
No password belongs in chat. Enrollment does not grant authority or test authentication.

## Migration and consumer boundary

Generic source migrated deliberately from Anor PR838 remote ea2f59e8144611cc4cd75c66771f530d5e436e70 and local 2ead4ef9691befac7d21f35d8348a44f197ff124.
Invoke/Runner/Transport retain bounded jobs, progress, export-first evidence and guest child isolation.
Credential retains DPAPI and private ACL persistence. Guest retains generic process observation, not product log markers, services or environment policy.
Common retains literal-name/admin guards. New/Remove and direct Reset fail closed; run checkpoint creation cannot replace a baseline.
Product scenarios and product diagnostics remain in Anor. Its existing commands remain available independently and have not been adopted or modified here.
Product owners must replace generic legacy entries with thin forwarders resolving this complete installed revision and passing grants unchanged.
Forwarders must stop if the canonical folder or capability is missing. They must not preserve a direct legacy mutation fallback.

Local fake tests: powershell -NoProfile -File Test-TestVmRunner.ps1 and Test-TestVmLease.ps1.
They never load Hyper-V transport for the fake lifecycle. Live two-slot acceptance remains #402, #224 parked, #360 deferred.

Normal Invoke-TestVm reads the per-VM CurrentUser DPAPI file without prompting when Credential is omitted. Use guest-local lab-admin; Cyg setup owns pair-unique password and 1Password recovery. Missing/unreadable or mismatched data fails with an explicit enrollment recovery step. The vault is outside normal runs. Both VM IDs require their own bound enrollment file under the actual runner identity.

For approved initial pair setup, Register-TestVmPairCredential -VmIds <01GUID>,<02GUID> prompts once and stores two separately bound protected files. Existing enrollment is never overwritten automatically. Cyg owns guest account creation and verifying that the account survives baseline restore.

### File provenance and deliberate adaptations

All migrated files were inspected at local source 2ead4ef9691befac7d21f35d8348a44f197ff124 against remote ea2f59e8144611cc4cd75c66771f530d5e436e70.
- Invoke-TestVm.ps1: preserve caller/scenario interface; add bound grant, unattended credential path and baseline verifier; attended default Before.
- TestVm.Runner.ps1: preserve lifecycle evidence/progress; reject abandonment, check durable grant, require bounded independent post-restore verification.
- TestVm.Transport.ps1: preserve bounded jobs/export-first recovery; validate grant under same-process reentrant mutex before mutating jobs; child never reacquires it.
- TestVm.Progress.ps1: preserve sanitized error codes and phase/deadline evidence.
- TestVm.Guest.ps1: preserve isolated scenario child and process observation; remove product markers, services and environment policy.
- TestVm.Credential.ps1: preserve CurrentUser DPAPI/private ACLs; add exact per-VM binding and explicit pair setup; normal reads never enroll.
- TestVm.Common.ps1: retain literal-name/admin guards; exclude provisioning defaults and product recipes.
- Test-TestVmRunner.ps1: retain 27 generic lifecycle/timeout/export regressions; exclude product scenario/diagnostic checks; supply explicit test grants.
- Checkpoint-TestVm.ps1: replace baseline-replacement behavior with grant-bound new run checkpoint only.
- Reset/New/Remove-TestVm.ps1: keep recognizable legacy names but refuse bypass/provisioning/deletion.
- TestVm.Lease.ps1 and Reserve/Get/Complete/Reconcile entry scripts plus Test-TestVmLease.ps1: new Vilya-owned durable lease policy and focused fake-boundary checks.

No Anor history was adopted or mutated; product scenarios remain outside this folder.
