# Repair the partial v2 installation

Run in the existing **Administrator Windows PowerShell 5.1** window. Use the
EXISTING NaryaLabRunner password chosen during v2 setup. This command preserves
the account and password, verifies the previous package and partial files, then
finishes custody and task registration. Do not delete the account or directories.

```powershell
$ErrorActionPreference = 'Stop'
$package = 'C:\Users\jerro\.codex\artifacts\narya-lab-runner-setup-v3'
$runner = Get-Credential -UserName 'JERROD-WIN-DEV\NaryaLabRunner' -Message 'Enter the EXISTING dedicated runner password; this repair does not reset it.'
try {
    & "$package\engine\Install-TestVmLabRunnerPackage.ps1" `
        -PackagePath $package `
        -ApprovedPackageHash '0620E0AC9D4A86CA078D64E7FB29CAB4869F24ED6A1AF6B2D54BEF0FD06AB3B0' `
        -CallerAccount 'JERROD-WIN-DEV\jerro' `
        -Install -ResumePartialInstallation `
        -ExpectedExistingRunnerSid 'S-1-5-21-715546998-4039569546-3317277171-1013' `
        -PreviousPackagePath 'C:\Users\jerro\.codex\artifacts\narya-lab-runner-setup-v2' `
        -ApprovedPreviousPackageHash 'BD6DDE79AE0350AD195FDECBB7BFEB0425436F41E0B59620992982E9E14A1069' `
        -RunnerCredential $runner
} finally { $runner = $null }
```

Expected: `InstalledNotStarted`, `CredentialsEnrolled=False`, `VmActions=0`.
Stop on any failure and preserve the exact error. Do not rerun blindly.
Keep this administrator window open for the private readiness receipt.

After successful installation only, use steps 3 and 4 of
`narya-lab-runner-setup-v2.commands.md` for native dedicated-account enrollment
and the fixed host-readiness task. Use the EXISTING runner password, not a new
one. Expected final receipt: `HostReadinessVerified`, dedicated RunnerSid,
`GuestAuthenticationAttempted=False`, `VmActions=0`.

Verified before delivery: 31 native PS5.1 host-only fixture checks and 6 generated
resource/adoption checks passed. The v3 package contains 44 files and one fixed
host-readiness job. Its ValidateOnly returned InstallationExists=True,
Changed=False, VmActions=0. Elevated ownership transfer and task registration
have not been executed by the assistant; this repair is their runtime check.

No installer job is approved in this package. No VM or lease changes follow from
this setup. #360 remains deferred.

