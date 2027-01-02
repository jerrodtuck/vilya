# The lab settings of one computer (#500): the refusal messages, the compare, the slot check and the return.
# Fake Hyper-V commands, a fake transport and temporary folders only. It needs no VM and no elevation.
# -Only runs the named cases.
param([string[]]$Only)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
$root=Join-Path $env:TEMP ('vilya-labsettings-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -Force|Out-Null
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
# The entry scripts load the engine again, so their state root comes from ProgramData. Keep it in the temporary folder.
$env:ProgramData=Join-Path $root 'programdata'
function Assert($Condition,[string]$Message){if(-not $Condition){throw "Assertion failed: $Message"}}
function DeniedFor([scriptblock]$Action,[string]$Pattern){$message='';try{& $Action|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match $Pattern) "Expected denial matching '$Pattern'; observed '$message'"}
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]1TB}}
$script:restored=@()
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){if($Action -eq 'Restore'){$script:restored+="$($Context.VmId)|$($Context.CheckpointId)"}}

$settingsPath=Get-TestVmLabSettingsPath
function New-Values {
 [ordered]@{version=1;host_id=$env:COMPUTERNAME;guest_user='lab-admin';free_space_minimum_gb=[ordered]@{reserve=40;return=10};slots=@(
  [ordered]@{slot='01';vm_id=[guid]::NewGuid().ToString();vm_name='fixture-vm-01';baseline_checkpoint_id=[guid]::NewGuid().ToString();baseline_checkpoint_name='fixture-baseline';guest_computer_name=$null},
  [ordered]@{slot='02';vm_id=[guid]::NewGuid().ToString();vm_name='fixture-vm-02';baseline_checkpoint_id=[guid]::NewGuid().ToString();baseline_checkpoint_name='fixture-baseline';guest_computer_name='FIXTURE-GUEST'})}
}
function Save-Values($Values){New-Item -ItemType Directory -Path (Split-Path -Parent $settingsPath) -Force|Out-Null;$Values|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $settingsPath -Encoding UTF8}
function Remove-Settings {Remove-Item -LiteralPath $settingsPath,(Get-TestVmLabCheckPath $settingsPath) -Force -ErrorAction SilentlyContinue}
function Confirm-Values {Write-TestVmLabCheckRecord $settingsPath (Read-TestVmLabSettings $settingsPath).Sha256}

# Fake Hyper-V for the slot check: each VM and baseline of $global:VilyaLabSettingsHv exists.
$global:VilyaLabSettingsHv=@()
function Get-VM {param($Id,$ErrorAction) @($global:VilyaLabSettingsHv|Where-Object {$_.vm_id -eq [string]$Id}|ForEach-Object {[pscustomobject]@{Id=[guid]$_.vm_id;Name=$_.vm_name;ParentSnapshotId=[guid]$_.baseline_checkpoint_id}})}
function Get-VMSnapshot {param($VM) @($global:VilyaLabSettingsHv|Where-Object {$_.vm_id -eq [string]$VM.Id}|ForEach-Object {[pscustomobject]@{Id=[guid]$_.baseline_checkpoint_id;Name=$_.baseline_checkpoint_name}})}
$global:VilyaLabSettingsBaselineSwitch=''
function Get-VMNetworkAdapter {param($VMSnapshot) [pscustomobject]@{SwitchName=$global:VilyaLabSettingsBaselineSwitch}}
function Invoke-SlotCheck([switch]$Record){
 $global:LASTEXITCODE=0
 $text=@(& "$PSScriptRoot\Test-TestVmLabSlots.ps1" -Record:$Record 6>&1|ForEach-Object {[string]$_}) -join "`n"
 [pscustomobject]@{Text=$text;Exit=$LASTEXITCODE}
}

$cases=[ordered]@{
 M1NoFile={
  Remove-Settings
  DeniedFor {Read-TestVmLabSettings} ("No lab settings file at "+[regex]::Escape($settingsPath)+"\. Copy lab-slots\.example\.json there and enter the values of your lab; see the guide")
  Assert ($settingsPath -eq (Join-Path $env:LOCALAPPDATA 'Vilya\Lab\lab-slots.json')) 'The settings are next to the credentials'
 }
 M2WrongContent={
  $at=[regex]::Escape($settingsPath)
  Save-Values (New-Values);'{not json'|Set-Content -LiteralPath $settingsPath
  DeniedFor {Read-TestVmLabSettings} "$at are not valid JSON"
  $v=New-Values;$v.Remove('guest_user');Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "$at has no key 'guest_user'"
  $v=New-Values;$v.slots[1].Remove('vm_name');Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "${at}: entry 2 has no key 'vm_name'"
  $v=New-Values;$v.slots[0].vm_id='not-an-id';Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "${at}: slot 01, key 'vm_id' is not a GUID"
  $v=New-Values;$v.slots[1].baseline_checkpoint_id=[string][guid]::Empty;Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "slot 02, key 'baseline_checkpoint_id' is not a GUID"
  $v=New-Values;$v.slots[1].slot='01';Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "${at}: slot 01 is in the file two times"
  $v=New-Values;$v.slots[1].vm_id=$v.slots[0].vm_id;Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "slot 02, key 'vm_id' names the VM of a different slot"
  $v=New-Values;$v.version=2;Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "unsupported value of key 'version'"
 }
 M3OtherHost={
  $v=New-Values;$v.host_id='OTHER-HOST';Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "names host OTHER-HOST; this host is $env:COMPUTERNAME"
 }
 M4ExampleValues={
  Save-Values (New-Values);Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'lab-slots.example.json') -Destination $settingsPath -Force
  DeniedFor {Read-TestVmLabSettings} 'These are the example values'
  $v=New-Values;$v.slots[0].vm_id='00000000-0000-4000-8000-000000000011';Save-Values $v
  DeniedFor {Read-TestVmLabSettings} 'These are the example values'
 }
 M5FreeSpaceFloor={
  $at=[regex]::Escape($settingsPath)
  $v=New-Values;$v.free_space_minimum_gb=5;Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "Invalid free_space_minimum_gb in lab-slots\.json \($at\)"
  $v=New-Values;$v.free_space_minimum_gb.other=5;Save-Values $v
  DeniedFor {Read-TestVmLabSettings} "Unknown free_space_minimum_gb key in lab-slots\.json \($at\)"
  foreach($case in @(@{Stage='reserve';Value=39;Floor=40},@{Stage='return';Value=9;Floor=10})){
   $v=New-Values;$v.free_space_minimum_gb[$case.Stage]=$case.Value;Save-Values $v
   DeniedFor {Read-TestVmLabSettings} "the lowest permitted value is $($case.Floor) GB"
   DeniedFor {Get-TestVmFreeSpaceMinimum $case.Stage} "the lowest permitted value is $($case.Floor) GB"
  }
  $v=New-Values;$v.free_space_minimum_gb.reserve=55;Save-Values $v
  Assert ((Get-TestVmFreeSpaceMinimum Reserve).MinimumGB -eq 55) 'A higher value applies'
 }
 C1CheckRecord={
  Remove-Settings;Save-Values (New-Values)
  $message='are not the file that last passed the slot check on this computer\. Run the read-only slot check, Test-TestVmLabSlots\.ps1'
  DeniedFor {Assert-TestVmLabSettingsChecked} $message
  Confirm-Values;$null=Assert-TestVmLabSettingsChecked
  Save-Values (New-Values)
  DeniedFor {Assert-TestVmLabSettingsChecked} $message
  Confirm-Values
  $record=Get-Content -LiteralPath (Get-TestVmLabCheckPath $settingsPath) -Raw|ConvertFrom-Json
  $record.host_id='OTHER-HOST';$record|ConvertTo-Json|Set-Content -LiteralPath (Get-TestVmLabCheckPath $settingsPath)
  DeniedFor {Assert-TestVmLabSettingsChecked} $message
 }
 C2ChangingEntries={
  Remove-Settings;Save-Values (New-Values)
  $id=[guid]::NewGuid();$baseline=[guid]::NewGuid();$unused=Join-Path $root 'unused'
  $entries=@{
   'Reserve-TestVm.ps1'={& "$PSScriptRoot\Reserve-TestVm.ps1" -VmId $id -BaselineCheckpointId $baseline -OwnerRepo fixture/repo -Issue 500 -Session fixture -Run fixture -ExpiresUtc ([datetime]::UtcNow.AddHours(1))}
   'Checkpoint-TestVm.ps1'={& "$PSScriptRoot\Checkpoint-TestVm.ps1" -VmId $id -BaselineCheckpointId $baseline -ReservationPath $unused -Token unused -Generation 1 -RunCheckpointName fixture}
   'Invoke-TestVm.ps1'={& "$PSScriptRoot\Invoke-TestVm.ps1" -ScenarioPath $unused -PayloadPath $unused -CheckpointName fixture -ArtifactsPath $unused -ReservationPath $unused -Token unused -Generation 1 -VerifyBaseline {$true} -GuestOnly}
  }
  foreach($name in @($entries.Keys)){
   DeniedFor $entries[$name] 'are not the file that last passed the slot check'
   Assert (-not (Test-Path -LiteralPath $env:ProgramData)) "${name}: no lease and no journal"
  }
  # Read-only entries are not stopped.
  DeniedFor {& "$PSScriptRoot\Get-TestVmReservation.ps1" -VmId $id} 'Cannot find path|does not exist'
  Confirm-Values
  DeniedFor $entries['Checkpoint-TestVm.ps1'] 'Reservation path mismatch'
 }
 S1SlotCheck={
  Remove-Settings
  $r=Invoke-SlotCheck
  Assert ($r.Exit -eq 0 -and $r.Text -ceq 'SKIP no lab settings on this computer') "No file: skip, exit 0; observed '$($r.Text)'"
  $v=New-Values;$v.host_id='OTHER-HOST';Save-Values $v
  $r=Invoke-SlotCheck
  Assert ($r.Exit -eq 0 -and $r.Text -match 'SKIP lab slots belong to host OTHER-HOST') "Other host: skip, exit 0; observed '$($r.Text)'"
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'lab-slots.example.json') -Destination $settingsPath -Force
  $r=Invoke-SlotCheck
  Assert ($r.Exit -eq 1 -and $r.Text -match 'These are the example values') "Example values: refused; observed '$($r.Text)'"
  $v=New-Values;Save-Values $v;$global:VilyaLabSettingsHv=@($v.slots[0]);$check=Get-TestVmLabCheckPath $settingsPath
  $r=Invoke-SlotCheck
  Assert ($r.Exit -eq 1 -and $r.Text -match 'FAIL slot 02' -and -not (Test-Path -LiteralPath $check)) "One failed slot writes no record; observed '$($r.Text)'"
  $global:VilyaLabSettingsHv=@($v.slots)
  $global:VilyaLabSettingsBaselineSwitch='fixture-switch';$r=Invoke-SlotCheck;$global:VilyaLabSettingsBaselineSwitch=''
  Assert ($r.Exit -eq 1 -and $r.Text -match 'FAIL slot 01' -and $r.Text -match 'the baseline has a connected network adapter' -and -not (Test-Path -LiteralPath $check)) "A connected baseline adapter fails the slot; observed '$($r.Text)'"
  $r=Invoke-SlotCheck
  $sha=(Get-FileHash -LiteralPath $settingsPath).Hash
  Assert ($r.Exit -eq 0 -and $r.Text.Contains("Settings SHA-256: $sha") -and $r.Text.Contains($settingsPath)) "Pass: hash and path; observed '$($r.Text)'"
  $null=Assert-TestVmLabSettingsChecked
  $passed=(Get-FileHash -LiteralPath $check).Hash
  $global:VilyaLabSettingsHv=@($v.slots[0]);$r=Invoke-SlotCheck
  Assert ($r.Exit -eq 1 -and (Get-FileHash -LiteralPath $check).Hash -eq $passed) 'A failed check leaves the earlier record'
 }
 S2RecordOutput={
  $v=New-Values;$v.free_space_minimum_gb.reserve=55;Save-Values $v;$global:VilyaLabSettingsHv=@($v.slots)
  $r=Invoke-SlotCheck -Record
  Assert ($r.Exit -eq 0 -and $r.Text -match 'PASS slot 01: VM found' -and $r.Text -match 'PASS slot 02: VM found') "Slot numbers; observed '$($r.Text)'"
  Assert ($r.Text -match 'Free-space minimum: Reserve 55 GB, return 10 GB' -and $r.Text -match 'Guest user set: yes' -and $r.Text.Contains((Get-FileHash -LiteralPath $settingsPath).Hash)) "Minimums, guest user and hash; observed '$($r.Text)'"
  $private=@($env:COMPUTERNAME,$settingsPath,'fixture-vm','fixture-baseline','FIXTURE-GUEST','lab-admin')+@($v.slots|ForEach-Object {$_.vm_id;$_.baseline_checkpoint_id})
  foreach($value in $private){Assert ($r.Text.IndexOf([string]$value,[StringComparison]::OrdinalIgnoreCase) -lt 0) "The record output holds no value of the lab: '$value'"}
 }
 R1ReturnUsesTheLease={
  # The settings change after Reserve to a different VM and baseline. Complete reverts only the leased pair.
  $id=[guid]::NewGuid();$baseline=[guid]::NewGuid();$otherVm=[guid]::NewGuid();$otherBaseline=[guid]::NewGuid()
  Write-TestVmFixtureSettings -VmId $id -BaselineId $baseline
  $grant=& {$env:ProgramData=Join-Path $root 'programdata';New-TestVmReservation $id $baseline fixture/repo 500 fixture run ([datetime]::UtcNow.AddHours(1))}
  Assert ((Read-TestVmLease $grant.ReservationPath).lab_settings_at_reserve.checked -eq $true) 'Reserve records the checked file'
  Write-TestVmFixtureSettings -VmId $otherVm -BaselineId $otherBaseline -Unchecked
  $artifacts=Join-Path $root 'return';New-Item -ItemType Directory -Path $artifacts|Out-Null
  $before=(Get-FileHash -LiteralPath $grant.ReservationPath).Hash;$script:restored=@()
  DeniedFor {Complete-TestVmReservation $otherVm $baseline $grant.ReservationPath $grant.Token $grant.Generation @{VmId=$otherVm;CheckpointId=$baseline;ArtifactsPath=$artifacts} {$true} 60} 'Reservation path mismatch'
  DeniedFor {Complete-TestVmReservation $id $otherBaseline $grant.ReservationPath $grant.Token $grant.Generation @{VmId=$id;CheckpointId=$otherBaseline;ArtifactsPath=$artifacts} {$true} 60} 'Grant invalid'
  Assert ((Get-FileHash -LiteralPath $grant.ReservationPath).Hash -eq $before -and -not $script:restored.Count) 'A different pair is refused with no change'
  Complete-TestVmReservation $id $baseline $grant.ReservationPath $grant.Token $grant.Generation @{VmId=$id;CheckpointId=$baseline;ArtifactsPath=$artifacts} {$true} 60
  Assert (($script:restored -join ';') -ceq "$id|$baseline") "Complete reverts only the leased pair; observed '$($script:restored -join ';')'"
  $sha=(Get-FileHash -LiteralPath $settingsPath).Hash
  $lease=Read-TestVmLease $grant.ReservationPath
  Assert ($lease.state -eq 'Available' -and $lease.lab_settings_at_return.checked -eq $false -and $lease.lab_settings_at_return.settings_sha256 -ceq $sha) 'The lease records the file of the return'
  $files=@(Get-ChildItem -LiteralPath $artifacts -Filter 'lab-settings-return-*.json')
  Assert ($files.Count -eq 1) 'The return writes one settings evidence file'
  $evidence=Get-Content -LiteralPath $files[0].FullName -Raw|ConvertFrom-Json
  Assert ($evidence.settings_sha256 -ceq $sha -and $evidence.note -ceq 'The lab settings file is not the file that passed the slot check.') 'The evidence says that the file is not the checked one'
 }
 R2FrozenExportGetsNoFile={
  $frozen=Join-Path $root 'frozen';New-Item -ItemType Directory -Path (Join-Path $frozen 'inner') -Force|Out-Null
  $evidence=Get-TestVmLabSettingsEvidence
  foreach($path in @($frozen,(Join-Path $frozen 'inner'))){Write-TestVmLabSettingsEvidence $evidence $path $frozen}
  Assert (-not @(Get-ChildItem -LiteralPath $frozen -Recurse -File).Count) 'No file goes into a frozen export'
  Write-TestVmLabSettingsEvidence $evidence $root $frozen
  Assert (@(Get-ChildItem -LiteralPath $root -Filter 'lab-settings-return-*.json').Count -eq 1) 'A folder outside the export gets the file'
 }
}
$failed=0;$programData=$env:ProgramData
try {
 foreach($name in @($cases.Keys)){
  if($Only -and $name -notin $Only){continue}
  $env:ProgramData=$programData
  try {& $cases[$name];Write-Host "PASS $name"}
  catch {$failed++;Write-Host "FAIL $name : $($_.Exception.Message)"}
 }
} finally {
 Remove-Variable -Name VilyaLabSettingsHv -Scope Global -ErrorAction SilentlyContinue
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-labsettings-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
if($failed){Write-Host "$failed case(s) failed";exit 1}
Write-Host 'PASS lab settings: messages, example values, free-space floor, check record, changing entries, slot check, record output and return'
