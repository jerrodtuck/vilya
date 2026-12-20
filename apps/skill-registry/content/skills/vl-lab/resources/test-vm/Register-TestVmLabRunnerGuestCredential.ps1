# Run interactively once as the dedicated Windows identity. No guest authentication.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.LabAdmission.ps1"
. "$PSScriptRoot\TestVm.Credential.ps1"
$root=Join-Path $env:ProgramData 'NaryaLabRunner'
$pin=Join-Path $root 'configuration.sha256';$null=Assert-TestVmLabProtectedPath $pin
$c=Read-TestVmLabConfiguration (Join-Path $root 'configuration.json') ((Get-Content $pin -Raw).Trim())
if([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -cne $c.RunnerSid){throw 'Enroll under the actual dedicated runner identity, never the caller.'}
Register-TestVmPairCredential -VmIds @($c.VmIds|ForEach-Object {[guid]$_}) -Directory (Join-Path $root 'credentials')
[pscustomobject]@{Disposition='LocalPairEnrollmentVerified';RunnerSid=$c.RunnerSid;GuestAuthenticationAttempted=$false;VmActions=0}
