# Claude Code turnover: #402 runner and CygNetMCP #224

The operator ended Codex ownership and requested all changes committed, a Claude
Code turnover, then conversation archival. Continue as one implementation owner;
do not relay status between orchestrators or create another lab project. #360 is
deferred. No installer success, release or signing is claimed.

## Checkout and commits

Repository: jerrodtuck/vilya. Worktree:
`C:\Users\jerro\.codex\worktrees\402-lab-workflow\vilya`.
Branch: `codex/402-runner-setup`. Parent setup commit:
`3a9e60276d177188fec9cd0fdc9b1e95941112ff`; underlying runner/session engine:
`79b3a48f704a8d5235f49c7e981545e71d979564`.
The commit containing this handoff includes all current runner fixes and generated
registry mirrors. Use `git log -1` for its exact pin. No push or merge was performed
for these setup commits. Local backup bundle is prepared outside the checkout at
`C:\Users\jerro\.codex\artifacts\402-claude-turnover.bundle`.

Live GitHub readback at turnover: Vilya PR406 is OPEN/DRAFT, branch
`codex/224-unstarted-return`, head79b3a48 above. PR407 is MERGED and is writing
rules, not unattended runner delivery. CygNetMCP PR227 is now MERGED at
`4a65d9bd561c7ec11d1c2e135bdab52ec647b6c6`; do not reuse old claims it is draft.
Owning issues: Vilya402 and CygNetMCP224.

## Actual host installation at turnover

Host `JERROD-WIN-DEV`; operator `jerro`. Dedicated local account
`JERROD-WIN-DEV\NaryaLabRunner`, enabled, SID
`S-1-5-21-715546998-4039569546-3317277171-1013`. Caller SID ends1001 with same
domain prefix. Operator chose password privately. Never reset or recreate it.

Operator executed installation and narrow configuration repair in an elevated
Windows PowerShell5.1 window. Do not run either installer or historical repair
again: the task and configuration pin now exist. No assistant-side provisioning,
task start, credential enrollment or VM action was performed during these repairs.

Task `NaryaLabRunner` EXISTS. Latest read-only COM readback verified:

- UserId is normalized by Windows to `NaryaLabRunner`; translation equals exact
  dedicated SID above. LogonType1 (password), RunLevel1 (highest).
- Exactly one fixed action: native System32 Windows PowerShell5.1,
  `-NoProfile -NonInteractive -File "C:\ProgramData\NaryaLabRunner\engine\Invoke-TestVmLabDispatcher.ps1"`.
  Working directory is installed `engine`; no triggers.
- ExecutionTimeLimit PT1H, MultipleInstances2 (IgnoreNew), state3 (Ready).
  LastTaskResult267011 (has not run), LastRunTime1999-11-30 default sentinel.
- DACL readback is
  `D:(A;;FA;;;SY)(A;;FA;;;BA)(A;;0x1200a9;;;S-1-5-21-715546998-4039569546-3317277171-1013)(A;;0x1200a9;;;S-1-5-21-715546998-4039569546-3317277171-1001)(A;;FR;;;S-1-5-21-715546998-4039569546-3317277171-1013)`.
  Scheduler expands generic rights, adds redundant runner read, and omits P.
  Corrected source verifier accepts exact cumulative rights for only these four
  trustees; rejects extra readers/writers. No task DACL modification was needed.
- Read-only final result: ExistingTaskDefinitionAndAccessVerifiedNotStarted,
  Changed=false, VmActions=0. This is task configuration verification, NOT actual
  password-logon/profile/DPAPI/runtime success.

## Repair ledger: do not repeat the same mistakes

1. Original non-elevated operator invocation refused before changes.
2. v2 elevated installation created account/admin membership and copied protected
   files, then failed assigning work-directory owner to dedicated SID. Setup did
   not enable existing administrator SeRestorePrivilege. Fixed by a scoped native
   token helper, checking privilege already exists and restoring prior state.
   No policy rights are granted. v3 explicit resume preserved original account.
3. v3 progressed to configuration but failed custody check: configuration.json
   administrator-owned yet inherited DACL. Passing an unchanged Get-Acl object to
   File.SetAccessControl did not mark sections modified. Fixed by fresh FileSecurity
   with explicit Access,Owner,Group SDDL sections (exclude Audit to avoid requesting
   SeSecurityPrivilege). Real temporary file test passes. Narrow operator repair
   applied this to configuration and proceeded to task registration.
4. Registration succeeded, then source validator falsely rejected unqualified
   UserId. Fixed to translate both approved and actual identity to exact SIDs.
5. Exact textual task DACL comparison also would reject Scheduler normalization.
   Fixed source to compare combined rights per exact trustee, rejecting unexpected
   ACEs/trustees/extra rights. Actual installed task passes corrected read-only
   source verification. Nothing was re-registered or started.

Installed engine is frozen **v3**, not current working-source fixes. Do not copy
new source into installation without an explicit pinned deployment and updated
configuration hash. Installed admission/provision validators retain old task
readback code; this is only called during provisioning, not ongoing dispatcher
admission. Current task was verified using corrected source externally. Installed
host-readiness fixture is older31-check version, not current38-check source.
Keep these differences explicit; do not claim installed/latest byte parity.

## Frozen packages and repair artifacts

Outside checkout under `C:\Users\jerro\.codex\artifacts`:

- `narya-lab-runner-setup-v2`: package.json SHA256
  BD6DDE79AE0350AD195FDECBB7BFEB0425436F41E0B59620992982E9E14A1069;
  43 files, fixed host-readiness only. Historical, superseded; do not rerun.
- `narya-lab-runner-setup-v3`: package.json SHA256
  0620E0AC9D4A86CA078D64E7FB29CAB4869F24ED6A1AF6B2D54BEF0FD06AB3B0;
  44 files, fixed host-readiness only. Installed bytes derive from this package.
- Installed configuration.json observed SHA256
  410E20A85FBA32EF4AA48CE7212359E0BB70D2328DB47B2A0A2AA9850607F327.
- `Repair-NaryaLabRunnerConfiguration.ps1`: narrow historical repair, operator
  ran it and registered task. Refuses existing task/pin; do not rerun.
- Historical command sheets and repair script are committed under sibling
  `402-runner-setup/` solely for evidence. Their Install/Resume/Repair blocks are
  NOT current next steps. No passwords or lease tokens are in this handoff.

## Verified tests and limits

Latest native command:
`powershell -NoProfile -File skills/vl-lab/resources/test-vm/Test-TestVmLabAdmission.ps1`
passed38checks in this root chat. Temp-only real file ACL copy, synthetic DPAPI,
admission negative cases, Task Scheduler unregistered definition, exact account
SID/local-name equivalence, generic/expanded task access equivalence, rejection
of extra task reader/writer, package validation/tamper rejection and parse checks.
No account/task/VM provisioning in fixture. It only queries existing token
privilege availability; elevated privilege enable/restore is setup runtime code,
not asserted tested by the non-elevated fixture.
Generated resource adoption/parity tests:6passed after sync. Actual task read-only
definition+access validation passed separately as described above.

## Immediate remaining runner work

Credential enrollment has been INSTRUCTED but NOT observed complete. Inspect
current state before acting. Native one-time command already supplied:

```text
runas /profile /user:JERROD-WIN-DEV\NaryaLabRunner "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NoExit -File C:\ProgramData\NaryaLabRunner\engine\Register-TestVmLabRunnerGuestCredential.ps1"
```

Operator enters existing dedicated password at native Windows prompt, then actual
isolated guests' lab-admin credential in new window. Do not transfer secrets via
chat. Expected LocalPairEnrollmentVerified, GuestAuthenticationAttempted=false,
VmActions=0. Requires actual current-user DPAPI enrollment for dedicated identity,
not the operator's existing bindings. Enrollment itself does not authenticate guest.

After actual success, fixed host-readiness request is
`{"JobId":"host-readiness"}` at installed inbox/request.json and on-demand task
start. No automatic trigger exists. Observe task completion and private
work/host-readiness.json; require actual HostReadinessVerified and exact runner
SID, local credential binding read success, no guest auth/VM actions. Task exit
code alone is insufficient. Do not fabricate this receipt or declare installer
testing complete from a host fixture. User wants recurring operator host prompts
eliminated, not another framework redesign.

## VM / lease state: last verified earlier, NOT refreshed at turnover

VM01 ID38d3b5ee-bcf9-4b2c-a596-51844545ea74, approved baseline checkpoint
be2db938-6662-4419-af64-ab27a00313c1. Last verified Running/disconnected, seven
snapshots, physical restored baseline, canonical Blocked generation7/Dirty.
Owner CygNetMCP issue224, session01a2898d-7ed0-70c3-8353-585350b1a1ef,
run2887ababc4cd40499f78d78bc7d56fde,
expiry2026-12-20T04:27:18.0781742Z. Expiry does not release ownership.

VM02 IDfdfccd61-8e30-4416-859d-37956b58afa0, approved baseline
ba7bdaab-a8d0-4240-8296-9c714bacca81. Last verified Off/disconnected,
three snapshots, Available generation2/Clean. Board projection may differ from
canonical host lease. Reconcile actual protected state before any operation; no
new reservation, forced release or manual lease edits are authorized by handoff.

VM01 genuine previous product export succeeded before restore; later verifier ACL
failed before receipt. GuestRoot may no longer exist after actual restore. Use
the reviewed ExistingVerifiedExport recovery path from79b3a48 with retained real
export and proper finite authority, not fake GuestRoot/marker or replayed export.
Recovery must produce verified clean and zero holders before availability.

## Installer work still incomplete

The package approves ONLY fixed host-readiness, no installer/recovery job. Current
product owner must bind a fresh finite job to dedicated identity, exact two-VM
allowlist, reviewed engine, protected callbacks/payload/verifier, evidence paths,
fresh run/deadlines and checked return. Historical c01 SessionPlan B4B31ED1... is
consumed; do not approve it again or copy its old dynamic custody assumptions.

Reusable source lives under
`C:\Users\jerro\AppData\Local\NaryaLab-402-caller-6f74b2ab209546c2a87066351aaa5b99\finite-402\cygnet224-reservation\product-session-draft`.
There is no fresh approved unbound c01 job at last product-owner review.
Existing roles under c01-servicing-corrected:
WindowsEligibility-c01.ps1 SHA C3512297483602FA8FAE4EB941473002415C35F53E36AC7289CDCCCE635E0C87;
WindowsContinuationProbe-c01.ps1 SHA EC46B6303871658BD8E1E84DEB701F531524C49E6D6B4182BC44DD4A8433DA2E;
ProductScenario.ps1 SHA07DB475B4959094769E4E0BCBB3EB48F9FFDE1969DAC31C56508A8DF1E3A9C14.
Recheck provenance/current product head rather than implicit reuse.

Installer lifecycle and actual one-admin-prompt customer UX remain UNVERIFIED.
Earlier genuine eligibility refused an expired/unactivated Windows11 Enterprise
Evaluation (Notification, zero grace,0xC004F00F, clock offset ~1hour); later actual
eligibility passed. Current OS validity/servicing must be measured for planned
window. Unexpected shutdown initiator remains UNKNOWN; no operator shutdown,
no retained1074 proof. Do not bypass activation/rearm/clock/UAC or infer no effects
from missing product receipts. Functional unattended admin test does not prove
interactive consent UX. No signing or production publication follows automatically.

## Policy block and ownership

Historical Codex tool rejection occurred BEFORE launch on a combined draft-write
and fixture-execution command, text `rejected: blocked by policy`, no detailed
reason or rejection ID. A separate PSDirect capability command was likewise
denied before process creation. Neither denial proves Windows privilege failure.
Do not reconstruct those denied operations in another writer/task to bypass review.
Later operator explicitly authorized corrected root-only host fixture; those runs
were permitted and passed. Thus there is no current blanket block on host-only
source/testing. Operator installed privileged artifacts manually as recorded.
Task execution is not proof all prospective jobs are permitted.

Prior product execution owner Cened chat01a2879c-7e14-75b2-be8e-7f13ae9471b1;
Cyg orchestrator01a2898d-7ed0-70c3-8353-585350b1a1ef. Reconcile one current owner
before product action. Root roster shows action-ownership, lab-skill and Planner
children COMPLETED; no running child or host job was created in turnover.

Current chat worktree attachment explicitly reports managed=false for402-lab-workflow,
402-action-ownership and384-progress-watch. Older unrelated attached trees have
unknown lifecycle. Operator explicitly requested archival after turnover; a
committed branch and external Git bundle preserve this source independently.
Needed private evidence stays outside the checkout at paths above. Successor
Claude Code identity is not known; verify actual checkout/evidence access before
claiming takeover. Do not archive/delete any other conversation or worktree.

## Starter for Claude Code

Read this handoff and current issue402/224 amendments. Verify branch and exact
commit, actual installed v3 vs latest source differences, existing task and current
protected lease without exposing tokens. Do not reinstall. Finish dedicated DPAPI
enrollment/readiness proof if not already done, then coordinate the one existing
product owner for checked gen7 return and one fresh approved installer test. Report
verified lifecycle outcome and any remaining interactive UX limitation. No lab
expansion, duplicate worker, repeated status relay, signing or #360 work.
