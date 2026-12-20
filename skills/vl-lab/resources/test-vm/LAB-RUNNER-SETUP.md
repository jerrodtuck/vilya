# One-time dedicated lab runner setup

The package is prepared, not provisioned. Host-only tests cover package admission,
tamper rejection and task-definition validation. Account creation, actual password
logon task registration, task ACLs and cross-process DPAPI have not run. The
administrator installation below is the first real provisioning test; retain any
failure and do not start a job after a failed step.

## What is approved in the initial package

Only `host-readiness`: it runs the fixed admission fixture in its own temporary
directory and reads the two local per-VM DPAPI bindings under the actual task
identity. It performs no guest authentication, reservation or VM operation.
The task has no triggers and accepts no executable command arguments.

There is no fresh approved product job. Historical c01 manifests are consumed,
and the dedicated identity changes credential and custody bindings. Do not label
those old inputs as a new approval. Administrator-approved product jobs can be
included with the package builder's `-ApprovedJobDirectories` only after the
product owner supplies a fresh exact job/plan. Its authority, VM, file hashes and
deadline are checked again before execution. Never reconstruct a previously
denied operation as a job.

## Preparation, ordinary native Windows PowerShell 5.1

Use the package path and digest from the separately saved package receipt. Do not
compute a replacement approval digest after changing the package.

```powershell
$package = '<exact PackagePath from the supplied receipt>'
$approvedHash = '<exact ApprovedPackageHash from the supplied receipt>'
& "$package\engine\Install-TestVmLabRunnerPackage.ps1" -PackagePath $package -ApprovedPackageHash $approvedHash -CallerAccount "$env:COMPUTERNAME\jerro" -ValidateOnly
```

Expected: `PackageValidatedNotInstalled`, `Changed=False`, `VmActions=0`.
This makes no account, task, credential or installed-directory changes.

## One administrator setup session

Open native Windows PowerShell 5.1 as Administrator once. Set `$package` and
`$approvedHash` to the same exact receipt values above. Then:

```powershell
$runner = Get-Credential -UserName "$env:COMPUTERNAME\NaryaLabRunner" -Message 'Choose a new unique password for the dedicated local lab runner. Do not use a host/production password.'
& "$package\engine\Install-TestVmLabRunnerPackage.ps1" -PackagePath $package -ApprovedPackageHash $approvedHash -CallerAccount "$env:COMPUTERNAME\jerro" -Install -CreateDedicatedAccount -RunnerCredential $runner
$runner = $null
```

This explicitly creates local `NaryaLabRunner`, adds it to local Administrators,
installs the frozen bundle at `C:\ProgramData\NaryaLabRunner`, and registers one
on-demand highest-privilege password-logon task. It does not start the task.
The dedicated administrator is a privileged account; the restrictions protect
against the ordinary caller, not compromise by an administrator.

Expected: `InstalledNotStarted`, `CredentialsEnrolled=False`, `VmActions=0`.
Existing account/root/task/pin causes refusal instead of replacement. A partial
installation is retained for explicit reconciliation; do not delete it or rerun
blindly. A password/batch-logon/GPO failure is a real setup failure. Do not change
Windows security policy to hide it.

### Reconcile the known failed ownership handoff

If the v2 setup created the dedicated account and copied the frozen files but
stopped while assigning the empty work directory to that account, do not delete
the account or installation. The corrected installer accepts explicit
`-ResumePartialInstallation`, the observed `-ExpectedExistingRunnerSid`, and
`-PreviousPackagePath` / `-ApprovedPreviousPackageHash`. It requires no existing
task, exact prior installed-file hashes, no unexpected files or reparse points,
empty work/credential/inbox directories, and the same enabled local administrator
account. It preserves the password. Anything else requires separate reconciliation.

The administrator token must already contain `SeRestorePrivilege`. Setup verifies
that before changes, enables it only around the directory ownership operation,
and restores the previous token state in `finally`. It grants no user right and
changes no Windows security policy. Native tests compile and query the helper;
actual administrator ownership transfer remains setup-time acceptance.

## Enroll once under the dedicated identity

From a normal command prompt, run the native Windows `runas` command:

```text
runas /profile /user:JERROD-WIN-DEV\NaryaLabRunner "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NoExit -File C:\ProgramData\NaryaLabRunner\engine\Register-TestVmLabRunnerGuestCredential.ps1"
```

Enter the new dedicated account password in the native `runas` prompt. In its
new window, enter the existing disposable pair's `lab-admin` Windows password in
the native credential prompt. No password belongs in chat, arguments, Git or a
request file. This writes two CurrentUser-DPAPI bindings and locally reads them
back. It does not authenticate to a guest. Expected:
`LocalPairEnrollmentVerified`, `GuestAuthenticationAttempted=False`, `VmActions=0`.
Close that enrollment window after inspecting the result. Normal jobs do not
call `Get-Credential` or access a recovery vault.

## Verify the installed task, ordinary caller

```powershell
$root = 'C:\ProgramData\NaryaLabRunner'
[IO.File]::WriteAllText("$root\inbox\request.json", '{"JobId":"host-readiness"}')
Start-ScheduledTask -TaskName NaryaLabRunner
Get-ScheduledTaskInfo -TaskName NaryaLabRunner
```

Wait for the task to stop. Expected scheduler result is `LastTaskResult=0` and
the private receipt `work\host-readiness.json` reports `HostReadinessVerified`
with the dedicated SID, no guest authentication and zero VM actions. The ordinary
caller intentionally cannot read runner-private work; inspect that receipt from
the already-authorized administrator session. If it fails, stop and preserve the
task result and private receipt. No automatic retry or product execution.

Successful host readiness establishes actual password-logon/profile/DPAPI and
fixed-task execution, not guest restore or installer correctness. Product jobs
must retain their separate approval, finite lease, real consent, source pins and
verified checked return. VM01's existing Blocked generation-7 grant must be
reconciled by its current owner; this package grants no takeover.

Keep #360 deferred. No signing or production publication is authorized.
