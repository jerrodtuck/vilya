[CmdletBinding()]
param([Parameter(Mandatory)][string]$PlanPath,[Parameter(Mandatory)][string]$ApprovedPlanHash,[switch]$PreflightOnly,
 [switch]$ElevatedSupervisor,[switch]$SessionWorker,[string]$ControllerId,[string]$ControlPath)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.SessionPlan.ps1"
. "$PSScriptRoot\TestVm.SessionIO.ps1"
. "$PSScriptRoot\TestVm.SessionEngine.ps1"
. "$PSScriptRoot\TestVm.SessionContinuation.ps1"
. "$PSScriptRoot\TestVm.SessionSupervisor.ps1"
if($SessionWorker){
 Assert-TestVmAdministrator
 $clock=[Diagnostics.Stopwatch]::StartNew()
 while(-not(Test-Path -LiteralPath $ControlPath)){if($clock.Elapsed.TotalSeconds -ge 30){throw 'Private assignment gate absent; no reservation attempted.'};Start-Sleep -Milliseconds 50}
 $null=Assert-TestVmSessionPrivatePath $ControlPath
 $plan=Read-TestVmSessionPlan $PlanPath $ApprovedPlanHash -ActiveSession
 $control=Get-Content -LiteralPath $ControlPath -Raw|ConvertFrom-Json
 $state=[pscustomobject]@{Plan=$plan;PlanHash=$ApprovedPlanHash;ControllerId=$ControllerId;ControlPath=$ControlPath;Sequence=0;Phase='Entry';HostPromptCount=$control.HostElevationRequests}
 Assert-TestVmSessionSupervision $state
 $null=Invoke-TestVmSessionLifecycle $state
 exit 0
}
$plan=Read-TestVmSessionPlan $PlanPath $ApprovedPlanHash
# The one compare of a session, before the reservation. -PreflightOnly only reads. The session's own return does not compare (#500).
if(-not $PreflightOnly){$null=Assert-TestVmLabSettingsChecked}
if(-not $PreflightOnly -and $plan.PSObject.Properties['Network']){$null=Get-TestVmRunNetwork ([guid]$plan.VmId)}
$admission=Get-TestVmSessionAdmission $plan
if($PreflightOnly){$admission;return}
if($admission.RequiresElevation){
 if($ElevatedSupervisor){throw 'Planned elevated session lacks actual required rights.'}
 $command='& ''{0}'' -PlanPath ''{1}'' -ApprovedPlanHash ''{2}'' -ElevatedSupervisor' -f $PSCommandPath.Replace("'","''"),$PlanPath.Replace("'","''"),$ApprovedPlanHash
 $child=Start-Process -FilePath (Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe') -Verb RunAs -WindowStyle Hidden -ArgumentList ('-NoProfile -NonInteractive -EncodedCommand '+[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))) -PassThru
 try{if(-not $child.WaitForExit([int][math]::Max(1,([datetime]::Parse($plan.DeadlineUtc).ToUniversalTime()-[datetime]::UtcNow).TotalMilliseconds+5000))){throw 'Elevated session wait expired; preserve uncertain ownership.'}}finally{$child.Dispose()}
 Get-Content -LiteralPath (Join-Path $plan.ArtifactsPath 'session-terminal.json') -Raw|ConvertFrom-Json
 return
}
Invoke-TestVmSessionSupervisor $plan ([IO.Path]::GetFullPath($PlanPath)) $ApprovedPlanHash $(if($ElevatedSupervisor){1}else{0})
