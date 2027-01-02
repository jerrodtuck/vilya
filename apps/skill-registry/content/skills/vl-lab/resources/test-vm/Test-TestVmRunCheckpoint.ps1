# Run checkpoint record, removal at the checked return and the free-space gate (#424).
# Fake Hyper-V commands and a fake transport only. It needs no VM and no elevation.
# -Only runs the named cases; the default runs every case.
param([string[]]$Only)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.SessionEngine.ps1"
$root=Join-Path $env:TEMP ('vilya-runcheckpoint-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -Force|Out-Null
function Get-TestVmStateRoot {$root}
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
# Checkpoint-TestVm.ps1 compares the settings before it creates a checkpoint (#500).
Write-TestVmFixtureSettings
function Assert($Condition,[string]$Message){if(-not $Condition){throw "Assertion failed: $Message"}}
function DeniedFor([scriptblock]$Action,[string]$Pattern){$message='';try{& $Action|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match $Pattern) "Expected denial matching '$Pattern'; observed '$message'"}

# The one free-space measurement, replaced.
$script:freeBytes=[long]500GB
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]$script:freeBytes}}

# Fake transport. Each call and each verification goes to one ordered log per case.
$script:realTransport=${function:Invoke-TestVmOperationLocked}
$script:log=$null;$script:removal=@{}
function Write-CallLog([string]$Line){Add-Content -LiteralPath $script:log -Value $Line}
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){
 if($Action -eq 'RemoveRunCheckpoint'){
  Write-CallLog ('Remove:'+$Context.RunCheckpointName)
  $result=$script:removal[[string]$Context.RunCheckpointName]
  if($result -eq 'throw'){throw 'Fixture removal failure'}
  if($result){return $result}
  return @{Disposition='Removed';Reason='Removed';MergeObserved=$false;ElapsedMilliseconds=[long]3}
 }
 Write-CallLog $Action
 if($Action -eq 'Inspect'){return @{Id=$Context.VmId;CheckpointId=$Context.CheckpointId;State='Running';Name='narya-test-fixture'}}
}
# The verifier runs in the engine's bounded job. Context.FailVerify names the verification (1 or 2) that fails.
$verifier={param($c) Add-Content -LiteralPath $c.Log -Value 'Verify';$count=@(Get-Content -LiteralPath $c.Log|Where-Object {$_ -eq 'Verify'}).Count;-not ($c.ContainsKey('FailVerify') -and $count -eq $c.FailVerify)}

function New-Slot([string[]]$Names=@()){
 $id=[guid]::NewGuid();$baseline=[guid]::NewGuid()
 $grant=New-TestVmReservation $id $baseline fixture/repo 424 fixture run ([datetime]::UtcNow.AddHours(1))
 if($Names.Count){
  $v=Read-TestVmLease $grant.ReservationPath
  $v|Add-Member -NotePropertyName run_checkpoints -NotePropertyValue @($Names|ForEach-Object {[pscustomobject]@{id=[guid]::NewGuid().ToString();name=$_;recorded_utc=[datetime]::UtcNow.ToString('o')}}) -Force
  Write-TestVmLease $grant.ReservationPath $v
 }
 $artifacts=Join-Path $root ([guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Path $artifacts|Out-Null
 $script:log=Join-Path $artifacts 'calls.log';New-Item -ItemType File -Path $script:log|Out-Null
 [pscustomobject]@{Id=$id;Baseline=$baseline;Grant=$grant;Artifacts=$artifacts;Log=$script:log;Context=@{VmId=$id;CheckpointId=$baseline;ArtifactsPath=$artifacts;Log=$script:log}}
}
function Complete-Slot($Slot){Complete-TestVmReservation $Slot.Id $Slot.Baseline $Slot.Grant.ReservationPath $Slot.Grant.Token $Slot.Grant.Generation $Slot.Context $verifier 20}
function Get-Calls($Slot){@(Get-Content -LiteralPath $Slot.Log) -join ','}
function Get-Lease($Slot){Read-TestVmLease $Slot.Grant.ReservationPath}
function Get-Receipt($Slot){@(Get-ChildItem -LiteralPath $Slot.Artifacts -Filter 'run-checkpoint-removal-*.json'|ForEach-Object {Get-Content -LiteralPath $_.FullName -Raw|ConvertFrom-Json})}

# Fake Hyper-V commands for the record step and the removal core.
$script:hv=@{}
function New-FakeSnapshot([guid]$Id,[string]$Name,$Parent=$null,[string]$File=$null){[pscustomobject]@{Id=$Id;Name=$Name;ParentSnapshotId=$Parent;HardDrives=@(if($File){[pscustomobject]@{Path=$File}})}}
function Get-VM{param($Id) $status='Operating normally';if($script:hv.MergePolls -gt 0){$script:hv.MergePolls--;$status='Merging disks (50%)'};[pscustomobject]@{Id=$Id;Name='narya-test-fixture';ParentSnapshotId=$script:hv.Parent;Status=$status;OperationalStatus=@('Ok');HardDrives=@()}}
# ListLag: the number of reads after Checkpoint-VM that do not yet list the new checkpoint, as Hyper-V did on slot 01.
function Get-VMSnapshot{param($VM)
 if(@($script:hv.Pending).Count){if($script:hv.ListLag -gt 0){$script:hv.ListLag--}else{$script:hv.Snaps=@($script:hv.Snaps)+@($script:hv.Pending);$script:hv.Pending=@()}}
 @($script:hv.Snaps)
}
function Checkpoint-VM{param($VM,$SnapshotName) $new=New-FakeSnapshot ([guid]::NewGuid()) $SnapshotName;if($script:hv.ListLag -gt 0){$script:hv.Pending=@($new)}else{$script:hv.Snaps=@($script:hv.Snaps)+@($new)}}
function Remove-VMSnapshot{param($VMSnapshot,[switch]$Confirm)
 $script:hv.Removed=@($script:hv.Removed)+@([string]$VMSnapshot.Name)
 if($script:hv.Stuck){return}
 $script:hv.Snaps=@($script:hv.Snaps|Where-Object {$_.Id -ne $VMSnapshot.Id})
 foreach($disk in @($VMSnapshot.HardDrives)){Remove-Item -LiteralPath $disk.Path -Force}
}
function Assert-TestVmAdministrator {}
function Reset-Hv([guid]$Baseline){$script:hv=@{Snaps=@(New-FakeSnapshot $Baseline 'baseline');Parent=$Baseline;Removed=@();Stuck=$false;MergePolls=0;ListLag=0;Pending=@()}}
function Invoke-Core([guid]$Baseline,[guid]$Target,[string]$Name,[int]$Wait=5,[string[]]$Disks=@()){Invoke-TestVmRunCheckpointRemovalCore -VmId ([guid]::NewGuid()) -VmName 'narya-test-fixture' -BaselineCheckpointId $Baseline -RunCheckpointId $Target -RunCheckpointName $Name -WaitSeconds $Wait -PollMilliseconds 50 -RecordedDisks $Disks}

# An ordinary approved recovery record for the Resume cases (the same shape as Test-TestVmRecovery.ps1).
function Protect-Record($Path){
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
 $acl=[Security.AccessControl.FileSecurity]::new();$acl.SetOwner($sid);$acl.SetAccessRuleProtection($true,$false)
 foreach($identity in @($sid.Value,'S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($identity),'FullControl','Allow'))}
 [IO.File]::SetAccessControl($Path,$acl)
}
function New-ResumeParameters($Slot){
 $holder=Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile -NonInteractive -Command exit 0' -PassThru
 $holderStart=$holder.StartTime.ToUniversalTime().ToString('o');$holder.WaitForExit()
 $journal=Join-Path $root "$($Slot.Id).json";Write-TestVmJournal $journal @{State='Dirty';CheckpointId=[string]$Slot.Baseline}
 $evidence=Join-Path $root "$($Slot.Id).evidence.json";'fixture observed evidence'|Set-Content -LiteralPath $evidence
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $record=@{version=1;authority_ref='fixture-only-human-approved-return-reference';runner_sid=$sid;observer_sid=$sid;intent='CheckedReturn';host_id=$env:COMPUTERNAME;vm_id=[string]$Slot.Id;baseline_checkpoint_id=[string]$Slot.Baseline;generation=$Slot.Grant.Generation;owner_repo='fixture/repo';issue='424';session='fixture';run='run';lease_state=(Get-Lease $Slot).state;authority_expires_utc=[datetime]::UtcNow.AddMinutes(15).ToString('o');observed_utc=[datetime]::UtcNow.ToString('o');prior_operation='fixture interrupted operation';holder_pid=$holder.Id;holder_started_utc=$holderStart;holder_state='Terminated';termination_evidence='fixture parent witnessed child exit';guest_state='Running';journal_hash=(Get-FileHash $journal).Hash;artifacts_path=$Slot.Artifacts;evidence_path=$evidence;evidence_hash=(Get-FileHash $evidence).Hash}
 $recordPath=Join-Path $root "$($Slot.Id).reconciliation.json";$record|ConvertTo-Json|Set-Content -LiteralPath $recordPath;Protect-Record $recordPath
 @{VmId=$Slot.Id;BaselineCheckpointId=$Slot.Baseline;ReservationPath=$Slot.Grant.ReservationPath;Token=$Slot.Grant.Token;Generation=$Slot.Grant.Generation;OwnerRepo='fixture/repo';Issue='424';Session='fixture';Run='run';ReconciliationPath=$recordPath;ApprovedRecordHash=(Get-FileHash $recordPath).Hash;ApprovedAuthorityRef=$record.authority_ref;ExpiresUtc=[datetime]::UtcNow.AddMinutes(10);Context=$Slot.Context;VerifyBaseline=$verifier;TimeoutSeconds=20}
}
function Set-LeaseState($Slot,[string]$State){$v=Get-Lease $Slot;$v.state=$State;Write-TestVmLease $Slot.Grant.ReservationPath $v}

$cases=[ordered]@{
 SessionCheckpointStep={
  # #500: the session compared before Reserve, so a later change of the file does not stop its checkpoint step.
  $s=New-Slot;Reset-Hv $s.Baseline
  Write-TestVmFixtureSettings -Unchecked
  try {
   New-TestVmSessionCheckpoint ([pscustomobject]@{VmId=[string]$s.Id;BaselineCheckpointId=[string]$s.Baseline;CheckpointName='session-run'}) $s.Grant
   Assert (((Get-Lease $s).run_checkpoints|ForEach-Object {$_.name}) -join ',' -ceq 'session-run') 'The session step creates and records its run checkpoint'
  } finally {Write-TestVmFixtureSettings}
 }
 T1RecordInOrder={
  $s=New-Slot;Reset-Hv $s.Baseline
  $first=New-TestVmRunCheckpointLocked -VmId $s.Id -BaselineCheckpointId $s.Baseline -ReservationPath $s.Grant.ReservationPath -Token $s.Grant.Token -Generation $s.Grant.Generation -RunCheckpointName 'run-a'
  $second=New-TestVmRunCheckpointLocked -VmId $s.Id -BaselineCheckpointId $s.Baseline -ReservationPath $s.Grant.ReservationPath -Token $s.Grant.Token -Generation $s.Grant.Generation -RunCheckpointName 'run-b'
  $records=@((Get-Lease $s).run_checkpoints)
  Assert ($records.Count -eq 2 -and $records[0].name -ceq 'run-a' -and $records[1].name -ceq 'run-b') 'Records keep creation order'
  Assert ([guid]$records[0].id -eq $first.Id -and [guid]$records[1].id -eq $second.Id) 'Records hold the read-back checkpoint IDs'
  Assert ($records[0].PSObject.Properties['disks'] -and $records[1].PSObject.Properties['disks']) 'Records hold the checkpoint disk paths'
  DeniedFor {New-TestVmRunCheckpointLocked -VmId $s.Id -BaselineCheckpointId $s.Baseline -ReservationPath $s.Grant.ReservationPath -Token $s.Grant.Token -Generation $s.Grant.Generation -RunCheckpointName 'run-a'} 'replacement prohibited'
  # A failed record write is a failed checkpoint step, and its error names the created checkpoint ID.
  $realWrite=${function:Write-TestVmLease};$message=''
  Set-Item -Path function:script:Write-TestVmLease -Value {throw 'Fixture lease write failure'}
  try {try {New-TestVmRunCheckpointLocked -VmId $s.Id -BaselineCheckpointId $s.Baseline -ReservationPath $s.Grant.ReservationPath -Token $s.Grant.Token -Generation $s.Grant.Generation -RunCheckpointName 'run-c'} catch {$message=$_.Exception.Message}}
  finally {Set-Item -Path function:script:Write-TestVmLease -Value $realWrite}
  $created=@($script:hv.Snaps|Where-Object {$_.Name -ceq 'run-c'})
  Assert ($created.Count -eq 1 -and $message -match 'lease record failed' -and $message -match [regex]::Escape([string]$created[0].Id)) "A failed record write names the created checkpoint ID; observed '$message'"
  Assert (@((Get-Lease $s).run_checkpoints).Count -eq 2) 'The lease keeps only the recorded checkpoints'
 }
 T1bReadbackWaitsForListing={
  # Slot 01 on 2026-12-21: Hyper-V created the checkpoint, but one immediate read listed none. The readback must wait for the listing.
  $s=New-Slot;Reset-Hv $s.Baseline;$script:hv.ListLag=3
  $created=New-TestVmRunCheckpointLocked -VmId $s.Id -BaselineCheckpointId $s.Baseline -ReservationPath $s.Grant.ReservationPath -Token $s.Grant.Token -Generation $s.Grant.Generation -RunCheckpointName 'run-a' -ReadbackSeconds 5 -ReadbackPollMilliseconds 50
  $records=@((Get-Lease $s).run_checkpoints)
  Assert ($records.Count -eq 1 -and [guid]$records[0].id -eq $created.Id -and $records[0].name -ceq 'run-a') 'A checkpoint listed late is read back and recorded'
  # A checkpoint that is never listed fails within the bound and is not recorded.
  $script:hv.ListLag=1000000;$timer=[Diagnostics.Stopwatch]::StartNew()
  DeniedFor {New-TestVmRunCheckpointLocked -VmId $s.Id -BaselineCheckpointId $s.Baseline -ReservationPath $s.Grant.ReservationPath -Token $s.Grant.Token -Generation $s.Grant.Generation -RunCheckpointName 'run-b' -ReadbackSeconds 1 -ReadbackPollMilliseconds 50} 'readback failed'
  Assert ($timer.Elapsed.TotalSeconds -lt 10 -and @((Get-Lease $s).run_checkpoints).Count -eq 1) 'Bounded readback, and no record for an unlisted checkpoint'
 }
 T2ReturnOrder={
  $s=New-Slot @('run-a');Complete-Slot $s
  Assert ((Get-Calls $s) -ceq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready,Verify,Remove:run-a,Verify') "Removal only after the first verification, then a second one; observed $(Get-Calls $s)"
  $v=Get-Lease $s
  Assert ($v.state -eq 'Available' -and @($v.run_checkpoint_outcomes).Count -eq 1 -and $v.run_checkpoint_outcomes[0].disposition -eq 'Removed') 'Removed and released'
  $receipt=@(Get-Receipt $s)
  Assert ($receipt.Count -eq 1 -and $receipt[0].completed -eq $true -and $receipt[0].outcomes[0].name -ceq 'run-a') 'Removal receipt in the artifacts'
  Assert (-not ((Get-Content -LiteralPath (Get-ChildItem -LiteralPath $s.Artifacts -Filter 'run-checkpoint-removal-*.json')[0].FullName -Raw) -match [regex]::Escape($s.Grant.Token))) 'Receipt holds no token'
 }
 T3NoRecordNoRemoval={
  $s=New-Slot;Complete-Slot $s
  Assert ((Get-Calls $s) -ceq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready,Verify') "An old lease without a record has no removal; observed $(Get-Calls $s)"
  Assert ((Get-Lease $s).state -eq 'Available') 'Old lease still releases'
 }
 T4FirstVerifyFails={
  $s=New-Slot @('run-a');$s.Context.FailVerify=1
  DeniedFor {Complete-Slot $s} 'ownership remains blocked'
  Assert ((Get-Calls $s) -ceq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready,Verify') "No removal when the baseline is not proven; observed $(Get-Calls $s)"
  Assert ((Get-Lease $s).state -eq 'Blocked') 'Lease Blocked'
 }
 T5SecondVerifyFails={
  $s=New-Slot @('run-a');$s.Context.FailVerify=2
  DeniedFor {Complete-Slot $s} 'ownership remains blocked'
  Assert ((Get-Calls $s) -ceq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready,Verify,Remove:run-a,Verify') "Second verification ran; observed $(Get-Calls $s)"
  Assert ((Get-Lease $s).state -eq 'Blocked') 'A damaged chain after removal stays Blocked'
 }
 T6RemovalErrorAndTimeout={
  $s=New-Slot @('run-a');$script:removal=@{'run-a'='throw'}
  try {DeniedFor {Complete-Slot $s} 'ownership remains blocked'} finally {$script:removal=@{}}
  $v=Get-Lease $s
  Assert ($v.state -eq 'Blocked' -and @($v.run_checkpoints).Count -eq 1) 'Removal error stays Blocked and keeps the record for a later recovery'
  $receipt=@(Get-Receipt $s)
  Assert ($receipt.Count -eq 1 -and $receipt[0].completed -eq $false) 'A failed removal still leaves its receipt'
  $baseline=[guid]::NewGuid();Reset-Hv $baseline;$target=[guid]::NewGuid()
  $file=Join-Path $root ([guid]::NewGuid().ToString('N')+'.avhdx');'disk'|Set-Content $file
  $script:hv.Snaps=@($script:hv.Snaps)+@(New-FakeSnapshot $target 'run-a' $baseline $file);$script:hv.Stuck=$true
  $timer=[Diagnostics.Stopwatch]::StartNew()
  DeniedFor {Invoke-Core $baseline $target 'run-a' 1} 'did not finish'
  Assert ($timer.Elapsed.TotalSeconds -lt 10) 'Bounded removal wait'
 }
 T7RecoveryAfterFailedRemoval={
  $s=New-Slot @('run-a');$script:removal=@{'run-a'='throw'}
  try {DeniedFor {Complete-Slot $s} 'ownership remains blocked'} finally {$script:removal=@{}}
  Assert ((Get-Lease $s).state -eq 'Blocked') 'Blocked before recovery'
  $script:removal=@{'run-a'=@{Disposition='Absent';Reason='NotListed';MergeObserved=$false;ElapsedMilliseconds=[long]0}}
  New-Item -ItemType File -Path $s.Log -Force|Out-Null
  $parameters=New-ResumeParameters $s
  try {Resume-TestVmReturn @parameters} finally {$script:removal=@{}}
  $v=Get-Lease $s
  Assert ($v.state -eq 'Available' -and $v.run_checkpoint_outcomes[0].disposition -eq 'Absent') 'An absent checkpoint counts as removed in the recovery return'
  Assert ((Get-Calls $s) -match 'Verify,Remove:run-a,Verify$') "Recovery return repeats the removal; observed $(Get-Calls $s)"
  $baseline=[guid]::NewGuid();Reset-Hv $baseline
  $result=Invoke-Core $baseline ([guid]::NewGuid()) 'run-a'
  Assert ($result.Disposition -eq 'Absent' -and -not @($script:hv.Removed).Count) 'Core reports an unlisted checkpoint as Absent without a removal call'
 }
 T7bAbsentWaitsForFilesAndMerge={
  # A checkpoint that is no longer listed counts as removed only when its recorded files are gone and no merge is reported.
  $baseline=[guid]::NewGuid();Reset-Hv $baseline;$target=[guid]::NewGuid()
  $file=Join-Path $root ([guid]::NewGuid().ToString('N')+'.avhdx');'disk'|Set-Content $file
  DeniedFor {Invoke-Core $baseline $target 'run-a' 1 @($file)} 'did not finish'
  Remove-Item -LiteralPath $file -Force
  $script:hv.MergePolls=3
  $result=Invoke-Core $baseline $target 'run-a' 5 @($file)
  Assert ($result.Disposition -eq 'Absent' -and $result.MergeObserved -and $script:hv.MergePolls -eq 0 -and -not @($script:hv.Removed).Count) 'Absent waits until no merge is reported'
  $v=[pscustomobject]@{run_checkpoints=@([pscustomobject]@{id=[string]$target;name='run-a';disks=@(5)})}
  DeniedFor {Get-TestVmRunCheckpointRecord $v} 'Invalid run checkpoint record'
 }
 T8RemovalChecks={
  $baseline=[guid]::NewGuid();$target=[guid]::NewGuid()
  foreach($check in @('Baseline','NameMismatch','DuplicateName','CurrentParent','HasChild')){
   Reset-Hv $baseline
   $script:hv.Snaps=@($script:hv.Snaps)+@(New-FakeSnapshot $target 'run-a' $baseline)
   $id=$target;$name='run-a'
   switch($check){
    Baseline {$id=$baseline;$name='baseline'}
    NameMismatch {$name='run-b'}
    DuplicateName {$script:hv.Snaps=@($script:hv.Snaps)+@(New-FakeSnapshot ([guid]::NewGuid()) 'run-a' $baseline)}
    CurrentParent {$script:hv.Parent=$target}
    HasChild {$script:hv.Snaps=@($script:hv.Snaps)+@(New-FakeSnapshot ([guid]::NewGuid()) 'child' $target)}
   }
   $result=Invoke-Core $baseline $id $name
   Assert ($result.Disposition -eq 'Retained' -and $result.Reason -eq $check -and -not @($script:hv.Removed).Count) "Check $check retains without a removal call"
  }
  Reset-Hv $baseline
  $file=Join-Path $root ([guid]::NewGuid().ToString('N')+'.avhdx');'disk'|Set-Content $file
  $script:hv.Snaps=@($script:hv.Snaps)+@(New-FakeSnapshot $target 'run-a' $baseline $file);$script:hv.MergePolls=2
  $result=Invoke-Core $baseline $target 'run-a'
  Assert ($result.Disposition -eq 'Removed' -and $result.MergeObserved -and -not (Test-Path -LiteralPath $file) -and @($script:hv.Removed) -ceq @('run-a')) 'A leaf is removed, its disk file is gone and a reported merge is recorded'
  # The real transport refuses a removal outside a checked return, and a checkpoint that the lease does not record.
  $s=New-Slot @('run-a');$record=@((Get-Lease $s).run_checkpoints)[0]
  $context=@{VmId=$s.Id;CheckpointId=$s.Baseline;VmName='narya-test-fixture';ReservationPath=$s.Grant.ReservationPath;Token=$s.Grant.Token;Generation=$s.Grant.Generation;RunCheckpointId=[guid]$record.id;RunCheckpointName='run-a'}
  DeniedFor {& $script:realTransport RemoveRunCheckpoint $context 5} 'only inside a checked return'
  $context.ReturnOnly=$true
  DeniedFor {& $script:realTransport RemoveRunCheckpoint $context 5} 'only inside a checked return'
  Set-LeaseState $s Returning
  $context.RunCheckpointId=[guid]::NewGuid()
  DeniedFor {& $script:realTransport RemoveRunCheckpoint $context 5} 'not recorded by this run'
  $context.RunCheckpointId=[guid]$record.id;$context.RunCheckpointName='run-b'
  DeniedFor {& $script:realTransport RemoveRunCheckpoint $context 5} 'not recorded by this run'
 }
 T9RetainedRecorded={
  $s=New-Slot @('run-a');$script:removal=@{'run-a'=@{Disposition='Retained';Reason='HasChild';MergeObserved=$false;ElapsedMilliseconds=[long]0}}
  try {Complete-Slot $s} finally {$script:removal=@{}}
  $v=Get-Lease $s
  Assert ($v.state -eq 'Available' -and @($v.retained_checkpoints).Count -eq 1 -and $v.retained_checkpoints[0].reason -eq 'HasChild') 'Retained checkpoint recorded with its reason in the lease; the return passes'
  $receipt=@(Get-Receipt $s)
  Assert ($receipt[0].outcomes[0].disposition -eq 'Retained' -and $receipt[0].outcomes[0].reason -eq 'HasChild') 'Retained checkpoint recorded in the artifacts'
 }
 T10NewestFirst={
  $s=New-Slot @('run-a','run-b');Complete-Slot $s
  Assert ((Get-Calls $s) -ceq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready,Verify,Remove:run-b,Remove:run-a,Verify') "Newest recorded checkpoint first; observed $(Get-Calls $s)"
 }
 T11ReserveBelowMinimum={
  $script:freeBytes=[long]10GB
  try {
   $id=[guid]::NewGuid()
   DeniedFor {New-TestVmReservation $id ([guid]::NewGuid()) fixture/repo 424 fixture run ([datetime]::UtcNow.AddHours(1))} 'refused: volume C:\\ has 10\.00 GB free; the minimum is 40\.00 GB'
   Assert (-not (Test-Path -LiteralPath (Get-TestVmLeasePath $id))) 'No lease written'
   $script:freeBytes=[long]500GB;$s=New-Slot;Complete-Slot $s;$before=(Get-FileHash $s.Grant.ReservationPath).Hash;$script:freeBytes=[long]10GB
   DeniedFor {New-TestVmReservation $s.Id $s.Baseline fixture/repo 424 fixture next ([datetime]::UtcNow.AddHours(1))} 'minimum is 40\.00 GB'
   Assert ((Get-FileHash $s.Grant.ReservationPath).Hash -eq $before) 'An Available lease is unchanged'
  } finally {$script:freeBytes=[long]500GB}
  $s=New-Slot;$v=Get-Lease $s
  Assert ($v.free_space_at_reserve.free_gb -eq 500 -and $v.free_space_at_reserve.minimum_gb -eq 40 -and $s.Grant.FreeSpace.FreeGB -eq 500) 'A passed gate returns and records the measured value'
 }
 T12ReturnBelowMinimum={
  $s=New-Slot @('run-a');$script:freeBytes=[long]5GB
  try {DeniedFor {Complete-Slot $s} 'refused: volume C:\\ has 5\.00 GB free; the minimum is 10\.00 GB'} finally {$script:freeBytes=[long]500GB}
  Assert ((Get-Lease $s).state -eq 'Reserved' -and (Get-Calls $s) -eq '') 'Refused before Returning; the lease stays Reserved'
  Complete-Slot $s
  Assert ((Get-Lease $s).state -eq 'Available' -and (Get-Lease $s).free_space_at_return.free_gb -eq 500) 'A later call passes'
  # Resume: refused before the renewal. The lease and the recovery record stay unconsumed.
  $s=New-Slot;Set-LeaseState $s Blocked;$parameters=New-ResumeParameters $s;$before=(Get-FileHash $s.Grant.ReservationPath).Hash;$script:freeBytes=[long]5GB
  try {DeniedFor {Resume-TestVmReturn @parameters} 'minimum is 10\.00 GB'} finally {$script:freeBytes=[long]500GB}
  Assert ((Get-FileHash $s.Grant.ReservationPath).Hash -eq $before -and (Get-Calls $s) -eq 'Inspect') 'Recovery gate leaves the Blocked lease unchanged'
  Resume-TestVmReturn @parameters
  Assert ((Get-Lease $s).state -eq 'Available') 'The same record passes after space is freed'
  # Session owned return: refused before its Blocked to Returning write.
  . "$PSScriptRoot\TestVm.SessionEngine.ps1"
  $s=New-Slot;Set-LeaseState $s Blocked;$before=(Get-FileHash $s.Grant.ReservationPath).Hash;$script:freeBytes=[long]5GB
  $state=[pscustomobject]@{Plan=[pscustomobject]@{SessionId='fixture';RunId='run';VmId=[string]$s.Id;BaselineCheckpointId=[string]$s.Baseline;RecoveryAuthorityRef='fixture-only';OperationTimeoutSeconds=5}}
  try {DeniedFor {Invoke-TestVmSessionOwnedReturn $state $s.Grant $s.Context} 'minimum is 10\.00 GB'} finally {$script:freeBytes=[long]500GB}
  Assert ((Get-FileHash $s.Grant.ReservationPath).Hash -eq $before) 'Session gate leaves the Blocked lease unchanged'
 }
 T13Minimums={
  $file=Join-Path $root 'slots.json'
  Assert ((Get-TestVmFreeSpaceMinimum Reserve (Join-Path $root 'absent.json')).MinimumGB -eq 40 -and (Get-TestVmFreeSpaceMinimum Return (Join-Path $root 'absent.json')).MinimumGB -eq 10) 'Code defaults without a file'
  '{"version":1}'|Set-Content $file
  Assert ((Get-TestVmFreeSpaceMinimum Reserve $file).Source -eq 'CodeDefault') 'Code default without a value'
  '{"free_space_minimum_gb":{}}'|Set-Content $file
  Assert ((Get-TestVmFreeSpaceMinimum Reserve $file).Source -eq 'CodeDefault' -and (Get-TestVmFreeSpaceMinimum Return $file).MinimumGB -eq 10) 'Code defaults for an empty block'
  '{"free_space_minimum_gb":{"reserve":55.5}}'|Set-Content $file
  Assert ((Get-TestVmFreeSpaceMinimum Reserve $file).MinimumGB -eq 55.5 -and (Get-TestVmFreeSpaceMinimum Reserve $file).Source -eq 'lab-slots.json' -and (Get-TestVmFreeSpaceMinimum Return $file).MinimumGB -eq 10) 'File value, and the default for the other stage'
  foreach($bad in @('{"free_space_minimum_gb":{"reserve":"40"}}','{"free_space_minimum_gb":{"reserve":0}}','{"free_space_minimum_gb":{"return":-1}}','{"free_space_minimum_gb":{"reserv":40}}','{"free_space_minimum_gb":40}','{"free_space_minimum_gb":{"return":null}}')){
   $bad|Set-Content $file
   DeniedFor {Get-TestVmFreeSpaceMinimum Reserve $file;Get-TestVmFreeSpaceMinimum Return $file} 'refused'
  }
  $shipped=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'lab-slots.example.json') -Raw|ConvertFrom-Json
  Assert ($shipped.free_space_minimum_gb.reserve -eq 40 -and $shipped.free_space_minimum_gb.return -eq 10) 'The example file holds the lowest permitted minimums'
 }
}
$failed=0
try {
 foreach($name in @($cases.Keys)){
  if($Only -and $name -notin $Only){continue}
  $script:removal=@{};$script:freeBytes=[long]500GB
  try {& $cases[$name];Write-Host "PASS $name"}
  catch {$failed++;Write-Host "FAIL $name : $($_.Exception.Message)"}
 }
} finally {
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-runcheckpoint-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
if($failed){Write-Host "$failed case(s) failed";exit 1}
Write-Host 'PASS run checkpoint record, removal at the checked return and free-space gate'
