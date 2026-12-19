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
- TestVm.Transport.ps1: preserve bounded jobs/export-first recovery; validate grants under the caller-owned mutex before mutating jobs; child never reacquires it.
- TestVm.Progress.ps1: preserve sanitized error codes and phase/deadline evidence.
- TestVm.Guest.ps1: preserve isolated scenario child and process observation; remove product markers, services and environment policy.
- TestVm.Credential.ps1: preserve CurrentUser DPAPI/private ACLs; add exact per-VM binding and explicit pair setup; normal reads never enroll.
- TestVm.Common.ps1: retain literal-name/admin guards; exclude provisioning defaults and product recipes.
- Test-TestVmRunner.ps1: retain 27 generic lifecycle/timeout/export regressions; exclude product scenario/diagnostic checks; supply explicit test grants.
- Checkpoint-TestVm.ps1: replace baseline-replacement behavior with grant-bound new run checkpoint only.
- Reset/New/Remove-TestVm.ps1: keep recognizable legacy names but refuse bypass/provisioning/deletion.
- TestVm.Lease.ps1 and Reserve/Get/Complete/Reconcile entry scripts plus Test-TestVmLease.ps1: new Vilya-owned durable lease policy and focused fake-boundary checks.

No Anor history was adopted or mutated; product scenarios remain outside this folder.

## Explicit checked-return recovery

`Reconcile-TestVmReservation` remains read-only. `Resume-TestVmReturn.ps1` is an exceptional checked-return entry, not a force unlock.
Its trusted caller must possess actual human-approved recovery for the exact owner, reservation and return action.
The caller independently pins the protected reconciliation path, SHA-256 and authority reference. A file claiming approval or a self-computed hash does not grant authority.
Do not call Resume merely because a PID disappeared, expiry passed or the mutex became available.

Resume requires VmId, BaselineCheckpointId, ReservationPath, Token, Generation, OwnerRepo, Issue, Session, Run, ReconciliationPath, ApprovedRecordHash, ApprovedAuthorityRef, ExpiresUtc, Context and VerifyBaseline. TimeoutSeconds bounds each stage.
The finite renewed expiry cannot exceed the recorded authority expiry or one hour from invocation.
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
| outer_timeout_seconds | Explicit enclosing budget exceeding all five per-stage ceilings plus actual overhead |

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

Budget all five waits, identity Inspect, custody checks and real supervisor overhead inside the explicit outer bound and renewed lease/authority.
Five 480-second ceilings already total 2,400 seconds; the earlier 2,100-second bound cannot cover this path.
Five 600-second ceilings plus 300 seconds of overhead need 3,300 seconds, with separate authority/lease headroom under the one-hour maximum.
The source rejects an outer bound no greater than five stage ceilings or a renewed expiry that cannot enclose the declared bound.
An independently reviewed caller must actually enforce its complete supervisor deadline; this declaration is not a watchdog implementation.
Adopt a new executing source pin serially. Never modify a live owner's pinned copy or issue a replacement reservation to evade recovery.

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
Use `-PreflightOnly` first. It parses native syntax/role ABI and validates frozen pins, payload membership, custody, identities and timing without loading credentials, reserving or elevating.
If current host rights permit, it reads current VM/baseline and availability. Otherwise admission explicitly reports RequiresAuthorizedHostEntry; actual inventory must pass in the one authorized elevated entry before reservation.
An approved hash is supplied through the independently trusted caller; hashing arbitrary input does not authorize it.
The finite supervisor requests RunAs at most once if needed. It creates one private kill-on-close Job and assigns the fixed canonical worker before opening its grant/secret gate.
Owned child operations inherit that session. No service, scheduled task, cached elevation, UAC policy change or unattended guest consent is created.
The generic Native.cs Job mechanism derives from reviewed source SHA 2DFE0B33C5292E9E6155FCA10C5E59793E5D0EFFAD341A5BC8F1CE6356653DC6.
That API has no suspended-create support. The fixed worker instead waits on exact private assignment/PID/controller evidence before any credential read or reserve.

Version1 plan fields:
- HostId, VmId, VmName, BaselineCheckpointId, BaselineCheckpointName, OwnerRepo, Issue, SessionId, RunId.
- AuthorityRef, ReturnAuthorityRef and GuestConsentAuthorityRef identify separately approved finite actions; host elevation grants no guest approval.
- ArtifactsPath is a new private per-run directory outside PayloadPath. DeadlineUtc is the whole-cycle UTC deadline; ExpiresUtc is the independently approved finite lease expiry after that deadline.
- PreflightTimeoutSeconds, ScenarioTimeoutSeconds, OperationTimeoutSeconds, BootTimeoutSeconds, ReturnTimeoutSeconds and ScenarioPhaseTimeoutSeconds are positive finite ceilings. Native admission rejects an infeasible phase sum. ReturnTimeoutSeconds must exceed four operation ceilings; scenario phase must enclose its runner substeps.
- SourcePins maps canonical TestVm.*.ps1, TestVm.Session.Native.cs, Invoke-TestVmSession.ps1 and Checkpoint-TestVm.ps1 filenames to SHA256.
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

### Interrupted unstarted session refusal

Resume also accepts independently approved `return_mode=Unstarted`, stage=BeforeGuestRoot, under the existing interrupted-owner authority/custody/termination/current-state checks.
It adds no unexpired Reserved exception. Require the actual unchanged Clean journal hash, no GuestRoot, and Boolean no_checkpoint/no_scenario/no_staging=true from observed lifecycle evidence.
Pin session_terminal_path/hash, session_plan_path/hash, preflight_evidence_path/hash and the original executed preflight_script_hash in the protected reconciliation record.
The original terminal must bind the same VM, generation, session/run and terminated PID with an Eligibility-phase original error and no successful return.
The original plan must match owner/run/VM/baseline and executed preflight hash. Genuine preflight evidence must report Boolean Eligible=false, a stable ReasonCode, null FailureStage and no ErrorClass, with exact VM/baseline and valid observation time.
Missing/ambiguous evidence or contradictory lifecycle state denies return. Never sweep arbitrary logs or manufacture a refusal from an exception.
The adapter reuses protected host-evidence Export and checked Restore/Ready/Verify. It copies the real refusal and terminal evidence, records PolicyRefusal and MarkerState=NotCreatedByController, and makes no claim about arbitrary guest-file absence.

OriginalError and ReturnError are separate terminal fields. ReturnError records only an allowlisted stage, exception class, stable ErrorId and time; it never serializes raw exception text or secrets.
Host export diagnostics distinguish setup, directory protection, source read, copy, source readback, receipt write and receipt readback. New export directories have explicit custody readback.
An empty export directory alone cannot identify a historical ACL cause. A successful disposable host-only replay does not establish why a different elevated execution failed.
Preserve the actual policy refusal even when an outer callback failed after writing it; its exact artifact/custody/hash must be independently bound before interrupted recovery.

### Native Windows PowerShell host-export path budget

Host evidence remains under the existing artifact root and unique protected prestage-return directory.
Within that exclusive directory, copies use collision-failing s0.evidence, s1.evidence and temporary .tmp names; the receipt uses r.json and r.json.tmp.
Do not use long GUID-based filenames inside an already deep directory. Native Windows PowerShell 5.1 reproduced a 300-character write as DirectoryNotFoundException (Win32 3) even though its 238-character directory existed.
The same actual-depth export with short filenames, atomic move and hash readback passes. This is a path-length defect, not an ACL conclusion.
A pure directory/temp/final/receipt path-budget check runs before any return-grant mutation and during native session prevalidation. Deeper layouts fail explicitly; no alternate root, LongPaths policy change or elevated retry is created.
A new independently approved recovery record and serial source-pin adoption are still required after a failed attempt; source repair does not authorize replay of a consumed record.

### Frozen target prefix and concurrent receipt protocol

Version1 session plans now require explicit literal NamePrefix. Native admission applies the runner's literal-name/prefix guard before any elevation request.
The controller propagates that exact approved prefix into Invoke-TestVmRun; it never derives a wider prefix or relaxes wildcard checks.
This prevents a narya-lab target from reaching a runner's unrelated legacy narya-test default after reservation/checkpoint.

Every participating concurrent session receipt reader/writer uses a stable private sidecar `<normalized-receipt-path>.lck`.
The exclusive file handle is bounded to at most one second and the supplied phase/whole deadline. It is held through reader stream disposal, or unique temporary creation/protection, same-directory atomic publication and hash readback.
Sidecars persist until the owning artifact lifecycle ends; IO never deletes one while holders/waiters may exist. Their ACL/owner must stay within runner, Administrators and SYSTEM.
Expected lock contention is bounded; true access denial fails immediately. All concurrent observers must use Read-TestVmSessionJson, not an uncoordinated Get-Content handle.
Publication uses same-directory MoveFileEx replace-existing/write-through. Only definite native sharing/lock errors32/33 permit one short publication retry while the original unique temp still exists; code5 and missing/malformed data never broaden retry or become success.
The immutable first-export manifest has one publisher before readers and remains outside the mutable receipt-lock inventory.
Supervisor evidence now records its stage, base exception class, HResult and native error without raw exception text.

Repair provenance: the initial delete-sharing/File.Replace correction still failed native concurrency with a missing-path observation; the subsequent MoveFileEx-only correction failed with native access code5 during overlap. Those two failures are retained, not reset.
The Planner then authorized the bounded coordinating sidecar correction. Native full-JSON concurrent reads/publications, bounded contention and actual access-denial checks pass under that revised protocol.
This fixes a reproduced IO protocol defect. The old live supervisor stored only IOException, so its exact historical native error remains unproven.
