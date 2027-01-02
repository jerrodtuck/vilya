# The one host right of the engine (#414): which caller each host check accepts.
# Fake Hyper-V commands, an in-process fake job and a replaced token function. No VM, no lease of the host and no elevation.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.SessionPlan.ps1"
$script:passed=0
function Assert($Condition,[string]$Message){if(-not $Condition){throw "Assertion failed: $Message"};$script:passed++}
function Get-Refusal([scriptblock]$Action){try{& $Action|Out-Null;''}catch{$_.Exception.Message}}
$refusal='^The caller must be a member of the Hyper-V Administrators group\. Elevation is not necessary\.$'

# R0 The real token reader, on the token of this process: a deny-only entry gives no right.
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$denyOnly=@($identity.Claims|Where-Object {$_.Type -like '*/denyonlysid'}|ForEach-Object {$_.Value})
$real=Get-TestVmHostToken
if($denyOnly -contains 'S-1-5-32-578'){Assert (-not $real.HyperVAdministrator) 'R0 a deny-only Hyper-V Administrators group does not pass'}
if($denyOnly -contains 'S-1-5-32-544'){Assert (-not $real.ElevatedAdministrator -and $real.DenyOnlyAdministrator) 'R0 a deny-only Administrators group is not an elevated Administrator'}
$principal=[Security.Principal.WindowsPrincipal]::new($identity)
foreach($sid in $denyOnly){Assert (-not $principal.IsInRole([Security.Principal.SecurityIdentifier]::new($sid))) "R0 IsInRole is false for the deny-only group $sid"}
Write-Host "PASS R0 the token reader counts enabled groups only (this token has $($denyOnly.Count) deny-only groups)"

# The four callers. Group has no Administrators entry at all. DenyAdmin is an Administrator who is not elevated.
$tokens=@{
 Group=@{HyperVAdministrator=$true;ElevatedAdministrator=$false;DenyOnlyAdministrator=$false}
 Elevated=@{HyperVAdministrator=$false;ElevatedAdministrator=$true;DenyOnlyAdministrator=$false}
 DenyAdmin=@{HyperVAdministrator=$false;ElevatedAdministrator=$false;DenyOnlyAdministrator=$true}
 None=@{HyperVAdministrator=$false;ElevatedAdministrator=$false;DenyOnlyAdministrator=$false}
}
$script:token=$tokens.None
function Get-TestVmHostToken {[pscustomobject]$script:token}

foreach($case in 'Group','Elevated'){$script:token=$tokens[$case];Assert ((Get-Refusal {Assert-TestVmHostRight}) -eq '') "R1 $case passes"}
foreach($case in 'DenyAdmin','None'){$script:token=$tokens[$case];Assert ((Get-Refusal {Assert-TestVmHostRight}) -match $refusal) "R1 $case is refused and the message names the group"}
Write-Host 'PASS R1 the group or an elevated Administrator passes; each other caller is refused'

$root=Join-Path $env:TEMP ('vilya-host-right-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
try{
 # Apart from the session inputs below: they are private, and the state folder admits the lab group (#441).
 function Get-TestVmStateRoot {Join-Path $root 'state'}
 function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]500GB}}
 $vmId=[guid]::NewGuid();$baseline=[guid]::NewGuid()
 $script:snaps=@();$script:jobs=0
 function Get-VM {param($Id) [pscustomobject]@{Id=$vmId;Name='narya-test-fixture';State='Running'}}
 function Get-VMSnapshot {param($VM) @($script:snaps)}
 function Checkpoint-VM {param($VM,$SnapshotName) $script:snaps=@($script:snaps)+[pscustomobject]@{Id=[guid]::NewGuid();Name=$SnapshotName;HardDrives=@()}}
 function Stop-VM {};function Start-VM {};function Restore-VMSnapshot {}
 function Import-Module {param($Name,$ErrorAction)}
 function Start-Job {param([object[]]$ArgumentList,[scriptblock]$ScriptBlock) $script:jobs++;$job=[pscustomobject]@{State='Completed';Output=@()};try{$job.Output=@(& $ScriptBlock @ArgumentList)}catch{$job.State='Failed'};$job}
 function Wait-Job {param($Job,$Timeout) $Job}
 function Receive-Job {param($Job,$ErrorAction) $Job.Output}
 function Remove-Job {param($Job,[switch]$Force,$ErrorAction)}
 function Reset-Snaps {$script:snaps=@([pscustomobject]@{Id=$baseline;Name='fixture';HardDrives=@()})}

 # R2 The run checkpoint step.
 $grant=New-TestVmReservation $vmId $baseline fixture/repo 414 fixture run ([datetime]::UtcNow.AddHours(1))
 foreach($case in 'Group','Elevated','DenyAdmin','None'){
  $script:token=$tokens[$case];Reset-Snaps
  $message=Get-Refusal {New-TestVmRunCheckpointLocked -VmId $vmId -BaselineCheckpointId $baseline -ReservationPath $grant.ReservationPath -Token $grant.Token -Generation $grant.Generation -RunCheckpointName "run-$case"}
  if($case -in 'Group','Elevated'){Assert ($message -eq '' -and @($script:snaps).Count -eq 2) "R2 $case creates the run checkpoint; observed '$message'"}
  else{Assert ($message -match $refusal -and @($script:snaps).Count -eq 1) "R2 $case creates no checkpoint; observed '$message'"}
 }
 Write-Host 'PASS R2 the run checkpoint step uses the host right'

 # R3 The Inspect step. A refused caller gets the group name, and no job starts.
 $context=@{VmId=$vmId;VmName='narya-test-fixture';CheckpointName='fixture'}
 foreach($case in 'Group','Elevated','DenyAdmin','None'){
  $script:token=$tokens[$case];Reset-Snaps;$script:jobs=0;$script:identity=$null
  $message=Get-Refusal {$script:identity=Invoke-TestVmOperation Inspect $context 20}
  if($case -in 'Group','Elevated'){Assert ($message -eq '' -and $script:identity.Id -eq $vmId -and $script:identity.CheckpointId -eq $baseline) "R3 $case inspects; observed '$message'"}
  else{Assert ($message -match $refusal -and $script:jobs -eq 0) "R3 $case is refused before the job; observed '$message'"}
 }
 Write-Host 'PASS R3 the Inspect step uses the host right and names the group'

 # R4 Session admission: no elevation for the host right, the elevated child only for an Administrator who can elevate.
 Write-TestVmJournal (Join-Path (Get-TestVmStateRoot) "$vmId.json") @{State='Clean';CheckpointId=[string]$baseline}
 Remove-Item -LiteralPath (Get-TestVmLeasePath $vmId) -Force
 $plan=[pscustomobject]@{VmId=[string]$vmId;VmName='narya-test-fixture';BaselineCheckpointName='fixture';BaselineCheckpointId=[string]$baseline;OperationTimeoutSeconds=20;SessionId='fixture'}
 foreach($case in 'Group','Elevated'){
  $script:token=$tokens[$case];Reset-Snaps;$script:jobs=0
  $admission=Get-TestVmSessionAdmission $plan
  Assert (-not $admission.RequiresElevation -and $admission.Inventory -eq 'Verified' -and $script:jobs -eq 1) "R4 $case needs no elevation and verifies the inventory"
 }
 $script:token=$tokens.DenyAdmin;$script:jobs=0
 $admission=Get-TestVmSessionAdmission $plan
 Assert ($admission.RequiresElevation -and $admission.Inventory -eq 'RequiresAuthorizedHostEntry' -and $script:jobs -eq 0) 'R4 an Administrator who is not elevated and not in the group gets the elevated child'
 $script:token=$tokens.None;$script:jobs=0
 $message=Get-Refusal {Get-TestVmSessionAdmission $plan}
 Assert ($message -match $refusal -and $script:jobs -eq 0) "R4 a caller with neither right is refused; observed '$message'"
 Write-Host 'PASS R4 session admission asks for elevation only from an Administrator who can elevate'

 # R5 The real session worker entry. An alias wins over the function that the entry loads, so it replaces the token.
 $control=Join-Path $root 'control.json';'{}'|Set-Content -LiteralPath $control
 $entry=(Join-Path $PSScriptRoot 'Invoke-TestVmSession.ps1').Replace("'","''")
 foreach($case in 'Group','Elevated','DenyAdmin','None'){
  $facts=($tokens[$case].GetEnumerator()|ForEach-Object {"$($_.Key)=`$$($_.Value.ToString().ToLowerInvariant())"}) -join ';'
  $command="function Get-FixtureHostToken {[pscustomobject]@{$facts}};Set-Alias Get-TestVmHostToken Get-FixtureHostToken;& '$entry' -PlanPath '$root\absent.json' -ApprovedPlanHash ('0'*64) -SessionWorker -ControllerId fixture -ControlPath '$control'"
  $ErrorActionPreference='Continue'
  $output=(@(& powershell.exe -NoProfile -NonInteractive -Command $command 2>&1)|Out-String) -replace '\s+',''
  $ErrorActionPreference='Stop'
  $named=$output -match 'memberoftheHyper-VAdministratorsgroup'
  if($case -in 'Group','Elevated'){Assert (-not $named -and $output -match 'absent\.json') "R5 $case passes the check and stops at the absent plan; observed '$output'"}
  else{Assert ($named -and $output -notmatch 'absent\.json') "R5 $case is refused with the group name; observed '$output'"}
 }
 Write-Host 'PASS R5 the session worker uses the host right'

 # R6 The two direct entries of the attended cycle name the group to a refused caller and write no state.
 . "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
 $savedAppData=$env:LOCALAPPDATA;$savedProgramData=$env:ProgramData
 try{
  Use-TestVmFixtureAppData $root;Write-TestVmFixtureSettings
  $env:ProgramData=Join-Path $root 'programdata'
  $id=[guid]::NewGuid()
  $entries=[ordered]@{
   'Reserve-TestVm.ps1'="-VmId $id -BaselineCheckpointId $id -OwnerRepo fixture/repo -Issue 414 -Session fixture -Run fixture -ExpiresUtc ([datetime]::UtcNow.AddHours(1))"
   'Invoke-TestVm.ps1'="-ScenarioPath unused -PayloadPath unused -CheckpointName fixture -ArtifactsPath unused -ReservationPath unused -Token unused -Generation 1 -VerifyBaseline {`$true} -GuestOnly"
  }
  foreach($name in $entries.Keys){
   foreach($case in 'DenyAdmin','None'){
    $facts=($tokens[$case].GetEnumerator()|ForEach-Object {"$($_.Key)=`$$($_.Value.ToString().ToLowerInvariant())"}) -join ';'
    $command="function Get-FixtureHostToken {[pscustomobject]@{$facts}};Set-Alias Get-TestVmHostToken Get-FixtureHostToken;& '$((Join-Path $PSScriptRoot $name).Replace("'","''"))' $($entries[$name])"
    $ErrorActionPreference='Continue'
    $output=(@(& powershell.exe -NoProfile -NonInteractive -Command $command 2>&1)|Out-String) -replace '\s+',''
    $ErrorActionPreference='Stop'
    Assert ($output -match 'memberoftheHyper-VAdministratorsgroup' -and -not (Test-Path -LiteralPath $env:ProgramData)) "R6 $name refuses $case with the group name and writes nothing; observed '$output'"
   }
  }
 }finally{$env:LOCALAPPDATA=$savedAppData;$env:ProgramData=$savedProgramData}
 Write-Host 'PASS R6 the direct cycle entries name the group'
 Write-Host "Test-TestVmHostRight: all checks passed ($script:passed assertions)."
}finally{
 $full=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-host-right-*'){Remove-Item -LiteralPath $full -Recurse -Force}
}
