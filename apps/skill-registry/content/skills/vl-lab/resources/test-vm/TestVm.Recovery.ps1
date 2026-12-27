# The trusted caller supplies independently approved path/hash/authority bindings.
# A JSON claim or a hash computed by an untrusted caller is not human authority.
function Resume-TestVmReturn {
 [CmdletBinding()]
 param([guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,
 [string]$OwnerRepo,[string]$Issue,[string]$Session,[string]$Run,
 [string]$ReconciliationPath,[string]$ApprovedRecordHash,[string]$ApprovedAuthorityRef,
 [datetime]$ExpiresUtc,[hashtable]$Context,[scriptblock]$VerifyBaseline,[int]$TimeoutSeconds=300)
 if(-not $VerifyBaseline -or $Context.VmId -ne $VmId -or $Context.CheckpointId -ne $BaselineCheckpointId -or -not $Context.ArtifactsPath){throw 'Exact checked-return context required.'}
 # Refuse before the lock and the record read: the lease and the recovery record stay unconsumed (#427).
 Assert-TestVmArtifactsPath $Context.ArtifactsPath Context
 if(-not $ApprovedAuthorityRef -or $ApprovedRecordHash -notmatch '^[A-Fa-f0-9]{64}$'){throw 'Independent trusted recovery approval is missing.'}
 $identity=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $m=Enter-TestVmLock $VmId
 try {
  if([IO.Path]::GetFullPath($ReservationPath) -ine [IO.Path]::GetFullPath((Get-TestVmLeasePath $VmId))){throw 'Reservation path mismatch.'}
  $v=Read-TestVmLease $ReservationPath
  if(-not $Token -or $v.token -cne $Token -or $v.generation -ne $Generation -or $v.vm_id -ne [string]$VmId -or $v.baseline_checkpoint_id -ne [string]$BaselineCheckpointId -or $v.owner_repo -cne $OwnerRepo -or $v.issue -cne $Issue -or $v.session -cne $Session -or $v.run -cne $Run){throw 'Recovery ownership mismatch.'}
  $file=Get-Item -LiteralPath $ReconciliationPath -ErrorAction Stop
  for($item=$file;$item;$item=$(if($item -is [IO.FileInfo]){$item.Directory}else{$item.Parent})){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unsafe reconciliation path.'}}
  $acl=Get-Acl -LiteralPath $file.FullName
  if($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $identity -or -not $acl.AreAccessRulesProtected){throw 'Untrusted reconciliation custody.'}
  foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
   if($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin @($identity,'S-1-5-18','S-1-5-32-544')){throw 'Broad reconciliation ACL.'}
  }
  $bytes=[IO.File]::ReadAllBytes($file.FullName)
  $hash=[Security.Cryptography.SHA256]::Create()
  try{$actual=([BitConverter]::ToString($hash.ComputeHash($bytes))).Replace('-','')}finally{$hash.Dispose()}
  if($actual -ine $ApprovedRecordHash){throw 'Reconciliation record changed.'}
  $record=[Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
  if($record.version -ne 1 -or $record.authority_ref -cne $ApprovedAuthorityRef -or $record.runner_sid -cne $identity -or $record.observer_sid -cne $identity -or $record.intent -cne 'CheckedReturn' -or $record.host_id -cne $env:COMPUTERNAME -or $record.vm_id -ne [string]$VmId -or $record.baseline_checkpoint_id -ne [string]$BaselineCheckpointId -or $record.generation -ne $Generation -or $record.owner_repo -cne $OwnerRepo -or $record.issue -cne $Issue -or $record.session -cne $Session -or $record.run -cne $Run -or $record.lease_state -cne $v.state){throw 'Recovery record binding mismatch.'}
  $now=[datetime]::UtcNow
  if($ExpiresUtc.ToUniversalTime() -le $now -or $ExpiresUtc.ToUniversalTime() -gt [datetime]::Parse($record.authority_expires_utc).ToUniversalTime() -or $ExpiresUtc.ToUniversalTime() -gt $now.AddHours(1) -or [datetime]::Parse($record.observed_utc).ToUniversalTime() -gt $now -or -not $record.prior_operation -or -not $record.termination_evidence -or $record.holder_state -cne 'Terminated' -or $record.guest_state -eq 'Unknown'){throw 'Recovery observations or finite authority invalid.'}
  $holderBoundary=Get-TestVmHolderBoundary $record
  if([long]$record.holder_pid -le 0 -or $holderBoundary -ge [datetime]::Parse($record.observed_utc).ToUniversalTime()){throw 'Prior holder identity ambiguous.'}
  $holder=Get-Process -Id $record.holder_pid -ErrorAction SilentlyContinue
  if($holder){throw 'Prior holder PID is live or reused; reconcile creation identity independently.'}
  $journal=Join-Path (Get-TestVmStateRoot) "$VmId.json"
  $journalHash=if(Test-Path -LiteralPath $journal){(Get-FileHash -LiteralPath $journal -Algorithm SHA256).Hash}else{'Absent'}
  if($record.journal_hash -ine $journalHash -or [IO.Path]::GetFullPath($record.artifacts_path) -ine [IO.Path]::GetFullPath($Context.ArtifactsPath) -or -not (Test-Path -LiteralPath $record.evidence_path) -or (Get-FileHash -LiteralPath $record.evidence_path -Algorithm SHA256).Hash -ine $record.evidence_hash){throw 'Journal or evidence observations changed.'}
  $observed=Invoke-TestVmOperationLocked Inspect $Context $TimeoutSeconds
  if($observed.Id -ne $VmId -or $observed.CheckpointId -ne $BaselineCheckpointId -or $observed.State -cne $record.guest_state){throw 'Guest identity or observed state changed.'}
  if($v.PSObject.Properties['recovery_record_hash'] -and $v.recovery_record_hash -eq $actual){throw 'Recovery authority already consumed; reconcile again.'}
  $preStaging=$null;$existingGuestReturn=$null;$retainedExport=$null;$unstarted=$null
  if($record.PSObject.Properties['return_mode']){
   if($record.return_mode -ceq 'PreStaging'){$preStaging=Get-TestVmPreStagingDescriptor $record $v $Context $actual $holderBoundary}
   elseif($record.return_mode -ceq 'Unstarted'){$unstarted=Get-TestVmUnstartedReturnDescriptor $record $v $Context $actual $holderBoundary}
   elseif($record.return_mode -ceq 'ExistingVerifiedExport'){$retainedExport=Get-TestVmRetainedExportDescriptor $record $v $Context}
   elseif($record.return_mode -ceq 'RecoverExistingGuestFromOff'){$existingGuestReturn=Get-TestVmOffReturnDescriptor $record $v $Context $TimeoutSeconds $ExpiresUtc $holderBoundary}
   else{throw 'Unsupported explicit recovery mode.'}
  }
  if($v.state -notin @('Blocked','Returning') -and -not ($v.state -eq 'Reserved' -and ([datetime]::Parse($v.expires_utc).ToUniversalTime() -le [datetime]::UtcNow -or $preStaging))){throw 'Ordinary healthy grant cannot be recovered.'}
  # Below the return minimum, refuse before the renewal: the lease and the record stay unconsumed (#424).
  $freeSpace=Assert-TestVmFreeSpace $VmId Return
  # Only now may authority renew the same grant for return, never scenario work.
  $v.expires_utc=$ExpiresUtc.ToUniversalTime().ToString('o')
  $v|Add-Member -NotePropertyName grant_scope -NotePropertyValue ReturnOnly -Force
  $v|Add-Member -NotePropertyName recovery_record_hash -NotePropertyValue $actual -Force
  $v.state='Returning';Write-TestVmLease $ReservationPath $v
  # An unstarted return has no GuestRoot. The verifier gets an engine-made run folder that no run staged (#425).
  $hostEvidence=$preStaging
  if($unstarted){$Context.GuestRoot=$unstarted.VerifierGuestRoot;$hostEvidence=$unstarted}
  Invoke-TestVmCheckedReturnLocked $v $VmId $BaselineCheckpointId $ReservationPath $Token $Generation $Context $VerifyBaseline $TimeoutSeconds $hostEvidence $existingGuestReturn $retainedExport -CheckedFreeSpace $freeSpace
 } finally {$m.ReleaseMutex();$m.Dispose()}
}

function Get-TestVmHolderBoundary($Record) {
 if(-not $Record.PSObject.Properties['holder_creation_mode']){return [datetime]::Parse($Record.holder_started_utc).ToUniversalTime()}
 if($Record.holder_creation_mode -cne 'BoundedInterval' -or ($Record.PSObject.Properties['holder_started_utc'] -and $Record.holder_started_utc)){throw 'Unsupported or conflicting holder creation identity.'}
 $auditFile=Read-TestVmProtectedEvidence $Record.holder_creation_audit_path $Record.holder_creation_audit_hash
 $armedFile=Read-TestVmProtectedEvidence $Record.holder_assignment_receipt_path $Record.holder_assignment_receipt_hash
 $terminalFile=Read-TestVmProtectedEvidence $Record.holder_termination_receipt_path $Record.holder_termination_receipt_hash
 $audit=[Text.Encoding]::UTF8.GetString($auditFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $armed=[Text.Encoding]::UTF8.GetString($armedFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $terminal=[Text.Encoding]::UTF8.GetString($terminalFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $earliest=[datetime]::Parse($Record.holder_creation_earliest_utc).ToUniversalTime();$latest=[datetime]::Parse($Record.holder_creation_latest_utc).ToUniversalTime()
 $assignment=[datetime]::Parse($audit.ArmedReceiptCreationUtc).ToUniversalTime();$terminated=[datetime]::Parse($terminal.FinishedUtc).ToUniversalTime()
 if($earliest -ge $latest -or $latest -ge $assignment -or $assignment -ge $terminated -or $terminated -gt [datetime]::Parse($Record.observed_utc).ToUniversalTime() -or $earliest -ne [datetime]::Parse($audit.LowerBoundUtc).ToUniversalTime() -or $latest -ne [datetime]::Parse($audit.UpperBoundUtc).ToUniversalTime() -or $audit.ExactProcessCreationUtc -ne $null -or $audit.Pid -ne $Record.holder_pid -or [math]::Abs(($latest-$earliest).TotalMilliseconds-[double]$audit.BoundMilliseconds) -gt 0.001){throw 'Holder interval conflicts with protected audit.'}
 if($audit.LowerBoundEvidence -notmatch 'Supervisor.*StartedUtc.*child' -or $audit.UpperBoundEvidence -notmatch 'event 40961 record(\d+) exact PID' -or [long]$Matches[1] -ne [long]$Record.holder_powershell_event_record_id -or $audit.NoAuditEnablementOrMutation -ne $true -or $audit.NoRawCommandLineInspectedOrEmitted -ne $true){throw 'Holder interval lacks approved provenance.'}
 if([datetime]::Parse($terminal.StartedUtc).ToUniversalTime() -ne $earliest -or [datetime]::Parse($armed.StartedUtc).ToUniversalTime() -ne $earliest -or $armed.ChildPid -ne $Record.holder_pid -or $terminal.ChildPid -ne $Record.holder_pid -or $armed.JobAssigned -ne $true -or $terminal.JobAssigned -ne $true -or $terminal.ZeroDescendants -ne $true -or $terminal.JobClosed -ne $true -or $armed.ArmTicks -ne $terminal.ArmTicks -or $armed.MonitorPid -ne $terminal.MonitorPid -or $armed.QpcFrequency -ne $terminal.QpcFrequency){throw 'Holder Job assignment/termination binding conflicts.'}
 $binding=$Record.holder_launch_binding
 if($binding.prior_operation -cne $Record.prior_operation -or $binding.run -cne $Record.run -or $binding.vm_id -ne $Record.vm_id -or $binding.generation -ne $Record.generation -or $binding.assignment_receipt_hash -ine $armedFile.Hash -or $binding.termination_receipt_hash -ine $terminalFile.Hash){throw 'Unique operation/run launch binding missing.'}
 # This is a chronology bound only. Never manufacture holder_started_utc from it.
 $latest
}
