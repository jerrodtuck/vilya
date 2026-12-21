# Run checkpoint record and removal at the checked return (#424).
# The caller owns the VM mutex. Only a checkpoint recorded in this run's lease is a removal candidate.
Set-StrictMode -Version Latest

# Creates the run checkpoint under the grant, reads it back and records its ID and name in the lease, in creation order.
function New-TestVmRunCheckpointLocked {
 param([guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,[string]$RunCheckpointName,[System.Management.Automation.PSCmdlet]$Cmdlet,[int]$ReadbackSeconds=30,[int]$ReadbackPollMilliseconds=250)
 $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId
 Assert-TestVmAdministrator
 if(-not $RunCheckpointName -or $RunCheckpointName -match '[\r\n\x00]'){throw 'Run checkpoint name required.'}
 $vm=Get-VM -Id $VmId
 if(@(Get-VMSnapshot -VM $vm | Where-Object {$_.Name -ceq $RunCheckpointName}).Count){throw 'Checkpoint exists; replacement prohibited.'}
 if(-not @(Get-VMSnapshot -VM $vm | Where-Object {$_.Id -eq $BaselineCheckpointId}).Count){throw 'Baseline missing.'}
 if($Cmdlet -and -not $Cmdlet.ShouldProcess([string]$VmId,'Create per-run checkpoint')){return}
 Checkpoint-VM -VM $vm -SnapshotName $RunCheckpointName
 # Hyper-V can list a new checkpoint a moment after Checkpoint-VM returns (slot 01, 2026-12-21: one immediate read found none).
 # Read back with a fresh VM object until the checkpoint is listed, within a bound.
 $timer=[Diagnostics.Stopwatch]::StartNew()
 while($true){
  $created=@(Get-VMSnapshot -VM (Get-VM -Id $VmId) | Where-Object {$_.Name -ceq $RunCheckpointName})
  if($created.Count -or $timer.Elapsed.TotalSeconds -ge $ReadbackSeconds){break}
  Start-Sleep -Milliseconds $ReadbackPollMilliseconds
 }
 if($created.Count -ne 1 -or [guid]$created[0].Id -eq $BaselineCheckpointId){throw "Run checkpoint readback failed ($($created.Count) checkpoints named '$RunCheckpointName' after $([int]$timer.Elapsed.TotalSeconds) s: $(@($created|ForEach-Object {[string]$_.Id}) -join ', ')); the checkpoint step failed, and a checkpoint that Hyper-V lists later is not recorded."}
 # The disk paths let a later return wait for their deletion even when the checkpoint is no longer listed.
 $disks=@($created[0].HardDrives | ForEach-Object {[string]$_.Path} | Where-Object {$_})
 $entry=[pscustomobject]@{id=[string]$created[0].Id;name=[string]$created[0].Name;disks=$disks;recorded_utc=[datetime]::UtcNow.ToString('o')}
 try {
  $v=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId
  $v|Add-Member -NotePropertyName run_checkpoints -NotePropertyValue @(@(Get-TestVmRunCheckpointRecord $v)+$entry) -Force
  Write-TestVmLease $ReservationPath $v
  $back=@(Get-TestVmRunCheckpointRecord (Read-TestVmLease $ReservationPath))
  if(-not $back.Count -or $back[-1].id -ne $entry.id -or $back[-1].name -cne $entry.name){throw 'Run checkpoint record readback failed.'}
 } catch {throw "Run checkpoint $($entry.id) was created, but its lease record failed; the checkpoint step failed."}
 [pscustomobject]@{Id=[guid]$entry.id;Name=$entry.name}
}

# An old lease has no record. No record means no removal.
function Get-TestVmRunCheckpointRecord($Lease) {
 if(-not $Lease.PSObject.Properties['run_checkpoints'] -or $null -eq $Lease.run_checkpoints){return @()}
 $records=@($Lease.run_checkpoints)
 foreach($record in $records){
  if(-not $record -or -not $record.PSObject.Properties['id'] -or -not $record.PSObject.Properties['name'] -or [guid]$record.id -eq [guid]::Empty -or -not [string]$record.name){throw 'Invalid run checkpoint record in the lease.'}
  if($record.PSObject.Properties['disks'] -and @(@($record.disks) | Where-Object {$_ -isnot [string] -or -not $_}).Count){throw 'Invalid run checkpoint record in the lease.'}
 }
 $records
}

# Runs inside the bounded Hyper-V job (and directly in the tests). It removes one checkpoint only when every check passes.
# A failed check returns Retained with its reason. An absent checkpoint counts as removed only after the same wait:
# its recorded disk files are gone and no merge is reported (a removal from an earlier return can still be finishing).
function Invoke-TestVmRunCheckpointRemovalCore {
 param([guid]$VmId,[string]$VmName,[guid]$BaselineCheckpointId,[guid]$RunCheckpointId,[string]$RunCheckpointName,[int]$WaitSeconds,[int]$PollMilliseconds=500,[string[]]$RecordedDisks=@())
 $vm=Get-VM -Id $VmId
 if($vm.Name -cne $VmName){throw 'VM renamed.'}
 $all=@(Get-VMSnapshot -VM $vm)
 $matching=@($all | Where-Object {[guid]$_.Id -eq $RunCheckpointId})
 $files=@($RecordedDisks | Where-Object {$_})
 $timer=[Diagnostics.Stopwatch]::StartNew();$merge=$false
 if(-not $matching.Count){$disposition='Absent';$outcomeReason='NotListed'}
 else {
  $reason=$null
  if($matching.Count -ne 1 -or $matching[0].Name -cne $RunCheckpointName){$reason='NameMismatch'}
  elseif(@($all | Where-Object {$_.Name -ceq $RunCheckpointName}).Count -ne 1){$reason='DuplicateName'}
  elseif($RunCheckpointId -eq $BaselineCheckpointId){$reason='Baseline'}
  elseif($vm.ParentSnapshotId -and [guid]$vm.ParentSnapshotId -eq $RunCheckpointId){$reason='CurrentParent'}
  elseif(@($all | Where-Object {$_.ParentSnapshotId -and [guid]$_.ParentSnapshotId -eq $RunCheckpointId}).Count){$reason='HasChild'}
  if($reason){return @{Disposition='Retained';Reason=$reason;MergeObserved=$false;ElapsedMilliseconds=[long]0}}
  # A leaf that is not the current parent needs no merge: Hyper-V deletes its disk files.
  $files=@(@($files)+@($matching[0].HardDrives | ForEach-Object {[string]$_.Path} | Where-Object {$_}) | Select-Object -Unique)
  Remove-VMSnapshot -VMSnapshot $matching[0] -Confirm:$false
  $disposition='Removed';$outcomeReason='Removed'
 }
 while($true){
  $current=Get-VM -Id $VmId
  $merging=([string]$current.Status -match 'Merg') -or (@(@($current.OperationalStatus) | Where-Object {[string]$_ -match 'Merg'}).Count -gt 0)
  if($merging){$merge=$true}
  $listed=@(Get-VMSnapshot -VM $current | Where-Object {[guid]$_.Id -eq $RunCheckpointId}).Count
  $present=@($files | Where-Object {Test-Path -LiteralPath $_}).Count
  if(-not $merging -and -not $listed -and -not $present){break}
  if($timer.Elapsed.TotalSeconds -ge $WaitSeconds){throw 'Run checkpoint removal did not finish in time.'}
  Start-Sleep -Milliseconds $PollMilliseconds
 }
 @{Disposition=$disposition;Reason=$outcomeReason;MergeObserved=$merge;ElapsedMilliseconds=[long]$timer.Elapsed.TotalMilliseconds}
}

# Internal: the caller owns the VM mutex, the grant is valid and the baseline verification passed.
# Removes the recorded checkpoints, newest first. Retained ones are recorded with their reason in the lease and the artifacts.
function Invoke-TestVmRunCheckpointRemovalLocked($v,[guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,[hashtable]$Context,[int]$TimeoutSeconds) {
 $records=@(Get-TestVmRunCheckpointRecord $v)
 if(-not $records.Count){return @()}
 if(-not $Context.ArtifactsPath -or -not (Test-Path -LiteralPath $Context.ArtifactsPath -PathType Container)){throw 'Run checkpoint removal needs the run artifacts folder.'}
 $outcomes=@();$completed=$false
 try {
  for($index=$records.Count-1;$index -ge 0;$index--){
   $record=$records[$index]
   $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
   $removal=$Context.Clone();$removal.RunCheckpointId=[guid]$record.id;$removal.RunCheckpointName=[string]$record.name
   $removal.RunCheckpointDisks=[string[]]@(if($record.PSObject.Properties['disks']){@($record.disks)})
   $result=@(Invoke-TestVmOperationLocked RemoveRunCheckpoint $removal $TimeoutSeconds)
   if($result.Count -ne 1 -or $null -eq $result[0] -or [string]$result[0].Disposition -cnotin @('Removed','Absent','Retained')){throw 'Run checkpoint removal result invalid.'}
   $outcomes+=[pscustomobject]@{id=[string]$record.id;name=[string]$record.name;disposition=[string]$result[0].Disposition;reason=[string]$result[0].Reason;merge_observed=[bool]$result[0].MergeObserved;elapsed_ms=[long]$result[0].ElapsedMilliseconds}
  }
  $completed=$true
 } finally {
  # Evidence even for a failed removal. It holds no token.
  $receipt=[ordered]@{schema=1;vm_id=[string]$VmId;generation=$Generation;baseline_checkpoint_id=[string]$BaselineCheckpointId;completed=$completed;outcomes=$outcomes;observed_utc=[datetime]::UtcNow.ToString('o')}
  $name='run-checkpoint-removal-'+[datetime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')+'.json'
  $receipt|ConvertTo-Json -Depth 6|Set-Content -LiteralPath (Join-Path $Context.ArtifactsPath $name) -Encoding UTF8
 }
 $v|Add-Member -NotePropertyName run_checkpoint_outcomes -NotePropertyValue @($outcomes) -Force
 $v|Add-Member -NotePropertyName retained_checkpoints -NotePropertyValue @($outcomes|Where-Object {$_.disposition -eq 'Retained'}) -Force
 Write-TestVmLease $ReservationPath $v
 $outcomes
}
