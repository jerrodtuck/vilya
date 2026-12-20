# Exact one-time commands — not executed

Package: `C:\Users\jerro\.codex\artifacts\narya-lab-runner-setup-v2`

Approved package SHA-256: `BD6DDE79AE0350AD195FDECBB7BFEB0425436F41E0B59620992982E9E14A1069`

Host-only result: 29 checks passed. Package: 43 files, one fixed host-readiness
job. No actual installation, account, task, guest credential enrollment or VM
operation has run. Real password-task/profile/DPAPI verification remains the
one-time setup acceptance below. Stop on any failure; preserve partial setup.
Keep the administrator setup window open until the final receipt is checked.

## 1. Validate, ordinary Windows PowerShell 5.1

```powershell
$package = 'C:\Users\jerro\.codex\artifacts\narya-lab-runner-setup-v2'
$approvedHash = 'BD6DDE79AE0350AD195FDECBB7BFEB0425436F41E0B59620992982E9E14A1069'
& "$package\engine\Install-TestVmLabRunnerPackage.ps1" -PackagePath $package -ApprovedPackageHash $approvedHash -CallerAccount 'JERROD-WIN-DEV\jerro' -ValidateOnly
```

Already verified here: `PackageValidatedNotInstalled`, Files 43, Jobs 1,
Changed False, VmActions 0. A changed hash or file must fail, not be re-approved
by recomputing the digest.

## 2. Install, one Administrator Windows PowerShell 5.1 window

These are privileged changes, supplied for the operator to run, not performed
by this preparation. They create the dedicated local administrator account,
protected code/configuration and one on-demand task, with no triggers.

```powershell
$ErrorActionPreference = 'Stop'
$package = 'C:\Users\jerro\.codex\artifacts\narya-lab-runner-setup-v2'
$approvedHash = 'BD6DDE79AE0350AD195FDECBB7BFEB0425436F41E0B59620992982E9E14A1069'
$runner = Get-Credential -UserName 'JERROD-WIN-DEV\NaryaLabRunner' -Message 'Choose a NEW unique password for this dedicated local lab runner; do not enter your host or production password.'
& "$package\engine\Install-TestVmLabRunnerPackage.ps1" -PackagePath $package -ApprovedPackageHash $approvedHash -CallerAccount 'JERROD-WIN-DEV\jerro' -Install -CreateDedicatedAccount -RunnerCredential $runner
$runner = $null
```

Expected: `InstalledNotStarted`, CredentialsEnrolled False, VmActions 0.
It never starts a task. If account, task or installation root already exists,
it refuses replacement. If registration, batch-logon rights or ACL readback
fails, stop; do not change policy, delete partial resources or rerun blindly.

## 3. Enroll under the dedicated Windows identity, once

Run this from a normal command prompt:

```text
runas /profile /user:JERROD-WIN-DEV\NaryaLabRunner "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NoExit -File C:\ProgramData\NaryaLabRunner\engine\Register-TestVmLabRunnerGuestCredential.ps1"
```

Enter the new NaryaLabRunner password at the native Windows prompt. In the new
PowerShell window, enter the existing disposable guests' `lab-admin` password
at the native credential prompt. Do not send either password through chat.

Expected: `LocalPairEnrollmentVerified`, GuestAuthenticationAttempted False,
VmActions 0. Both bindings are CurrentUser DPAPI for the dedicated identity.
Close this enrollment window after checking success. No guest login occurs.

## 4. Verify actual unattended task execution

From ordinary PowerShell:

```powershell
[IO.File]::WriteAllText('C:\ProgramData\NaryaLabRunner\inbox\request.json', '{"JobId":"host-readiness"}')
Start-ScheduledTask -TaskName NaryaLabRunner
Get-ScheduledTaskInfo -TaskName NaryaLabRunner
```

After it stops, LastTaskResult must be 0. In the still-open administrator setup
window inspect the private result:

```powershell
Get-Content -LiteralPath 'C:\ProgramData\NaryaLabRunner\work\host-readiness.json' -Raw
```

Required result: HostReadinessVerified, actual dedicated RunnerSid,
GuestAuthenticationAttempted False and VmActions 0. This job runs the fixed
host-only fixture and verifies both local credential bindings, without a vault,
guest login, reservation or VM mutation. A task result alone is insufficient;
the private readiness receipt is required. If missing or failed, stop.

## Product testing is a separate approved job

The initial package intentionally contains no installer job. The existing product
owner confirmed that only consumed historical c01 plans exist; a fresh verifier,
payload/role binding, deadlines, authority and dedicated-identity custody are
still required. Do not reuse those old plans or declare them approved.

The setup package is not an installer success claim. VM01's Blocked generation-7
grant stays with its current owner; no takeover or direct lease edit follows.
No signing, production release or #360 work is authorized. #360 remains deferred.

