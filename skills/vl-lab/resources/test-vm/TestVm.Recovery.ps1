# The trusted caller supplies independently approved path/hash/authority bindings.
# A JSON claim or a hash computed by an untrusted caller is not human authority.
function Resume-TestVmReturn {
 [CmdletBinding()]
 param([guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,
 [string]$OwnerRepo,[string]$Issue,[string]$Session,[string]$Run,
 [string]$ReconciliationPath,[string]$ApprovedRecordHash,[string]$ApprovedAuthorityRef,
 [datetime]$ExpiresUtc,[hashtable]$Context,[scriptblock]$VerifyBaseline,[int]$TimeoutSeconds=300)
 if(-not $VerifyBaseline -or $Context.VmId -ne $VmId -or $Context.CheckpointId -ne $BaselineCheckpointId -or -not $Context.ArtifactsPath){throw 'Exact checked-return context required.'}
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
  if([long]$record.holder_pid -le 0 -or [datetime]::Parse($record.holder_started_utc).ToUniversalTime() -ge [datetime]::Parse($record.observed_utc).ToUniversalTime()){throw 'Prior holder identity ambiguous.'}
  $holder=Get-Process -Id $record.holder_pid -ErrorAction SilentlyContinue
  if($holder){throw 'Prior holder PID is live or reused; reconcile creation identity independently.'}
  $journal=Join-Path (Get-TestVmStateRoot) "$VmId.json"
  $journalHash=if(Test-Path -LiteralPath $journal){(Get-FileHash -LiteralPath $journal -Algorithm SHA256).Hash}else{'Absent'}
  if($record.journal_hash -ine $journalHash -or [IO.Path]::GetFullPath($record.artifacts_path) -ine [IO.Path]::GetFullPath($Context.ArtifactsPath) -or -not (Test-Path -LiteralPath $record.evidence_path) -or (Get-FileHash -LiteralPath $record.evidence_path -Algorithm SHA256).Hash -ine $record.evidence_hash){throw 'Journal or evidence observations changed.'}
  $observed=Invoke-TestVmOperationLocked Inspect $Context $TimeoutSeconds
  if($observed.Id -ne $VmId -or $observed.CheckpointId -ne $BaselineCheckpointId -or $observed.State -cne $record.guest_state){throw 'Guest identity or observed state changed.'}
  if($v.PSObject.Properties['recovery_record_hash'] -and $v.recovery_record_hash -eq $actual){throw 'Recovery authority already consumed; reconcile again.'}
  $preStaging=$null
  if($record.PSObject.Properties['return_mode']){
   if($record.return_mode -cne 'PreStaging'){throw 'Unsupported explicit recovery mode.'}
   $preStaging=Get-TestVmPreStagingDescriptor $record $v $Context $actual
  }
  if($v.state -notin @('Blocked','Returning') -and -not ($v.state -eq 'Reserved' -and ([datetime]::Parse($v.expires_utc).ToUniversalTime() -le [datetime]::UtcNow -or $preStaging))){throw 'Ordinary healthy grant cannot be recovered.'}
  # Only now may authority renew the same grant for return, never scenario work.
  $v.expires_utc=$ExpiresUtc.ToUniversalTime().ToString('o')
  $v|Add-Member -NotePropertyName grant_scope -NotePropertyValue ReturnOnly -Force
  $v|Add-Member -NotePropertyName recovery_record_hash -NotePropertyValue $actual -Force
  $v.state='Returning';Write-TestVmLease $ReservationPath $v
  Invoke-TestVmCheckedReturnLocked $v $VmId $BaselineCheckpointId $ReservationPath $Token $Generation $Context $VerifyBaseline $TimeoutSeconds $preStaging
 } finally {$m.ReleaseMutex();$m.Dispose()}
}
