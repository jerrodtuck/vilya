# Fixed task action. No task arguments, paths, expressions or credentials accepted.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
if($args.Count){throw 'Dispatcher accepts no arguments.'}
. "$PSScriptRoot\TestVm.LabAdmission.ps1"
$root=Join-Path $env:ProgramData 'NaryaLabRunner';$configuration=Join-Path $root 'configuration.json'
$pin=Join-Path $root 'configuration.sha256';$null=Assert-TestVmLabProtectedPath $pin
$hash=(Get-Content -LiteralPath $pin -Raw).Trim();$c=Read-TestVmLabConfiguration $configuration $hash
if([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -cne $c.RunnerSid){throw 'Dedicated lab identity required; no interactive identity substitution.'}
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Approved dedicated highest task rights absent.'}
. "$PSScriptRoot\TestVm.SessionIO.ps1"
. "$PSScriptRoot\TestVm.SessionPlan.ps1"
$id=Read-TestVmLabRequest (Join-Path $root 'inbox\request.json')
$resolved=Resolve-TestVmLabJob $c $root $id
if($resolved.Job.Route -eq 'HostReadiness'){
 . "$PSScriptRoot\TestVm.Credential.ps1"
 & "$PSScriptRoot\Test-TestVmLabAdmission.ps1"
 foreach($vmId in $c.VmIds){$credentialPath=Join-Path $root "credentials\$env:COMPUTERNAME-$vmId.bin";$null=Get-TestVmCredentialFile $credentialPath 'lab-admin' ([guid]$vmId)}
 Write-TestVmSessionJson (Join-Path $root 'work\host-readiness.json') @{Disposition='HostReadinessVerified';RunnerSid=$c.RunnerSid;GuestAuthenticationAttempted=$false;VmActions=0;ObservedUtc=[datetime]::UtcNow.ToString('o')}
 return
}
$copy=Copy-TestVmLabJob $c $resolved $root
$audit=Join-Path $copy.Work 'dispatcher.json'
Write-TestVmSessionJson $audit @{JobId=$id;ApprovalHash=$resolved.ApprovalHash;RunnerSid=$c.RunnerSid;ObservedUtc=[datetime]::UtcNow.ToString('o');Disposition='Admitted';PolicyRouteRef=$resolved.Job.PolicyRouteRef}
try{
 # Recheck administrator inputs immediately before the single fixed finite controller.
 $null=Read-TestVmLabConfiguration $configuration $hash;$null=Resolve-TestVmLabJob $c $root $id
 & $copy.Entry -PlanPath $copy.PlanPath -ApprovedPlanHash $copy.PlanHash
 $terminalPath=Join-Path $copy.Work 'artifacts\session-terminal.json'
 if(-not(Test-Path -LiteralPath $terminalPath -PathType Leaf)){throw 'Controller returned without terminal evidence.'}
 $terminal=Read-TestVmSessionJson $terminalPath
 Assert-TestVmLabTerminal $terminal
 Write-TestVmSessionJson $audit @{JobId=$id;ApprovalHash=$resolved.ApprovalHash;ObservedUtc=[datetime]::UtcNow.ToString('o');Disposition='ControllerReturned';TerminalPath=(Join-Path $copy.Work 'artifacts\session-terminal.json')}
}catch{
 Write-TestVmSessionJson $audit @{JobId=$id;ApprovalHash=$resolved.ApprovalHash;ObservedUtc=[datetime]::UtcNow.ToString('o');Disposition='Stopped';ExceptionClass=$_.Exception.GetBaseException().GetType().Name}
 throw 'Lab job stopped; retain canonical receipts and existing ownership. No automatic retry.'
}
