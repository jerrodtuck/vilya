# Fake trusted-caller authority fixtures; no human approval or VM recovery is inferred.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
$root=Join-Path $env:TEMP ('vilya-recovery-'+[guid]::NewGuid().ToString('N'))
function Get-TestVmStateRoot {$root}
function Assert($condition,$message){if(-not $condition){Write-Host $message;throw $message}}
function Denied([scriptblock]$Action){$denied=$false;try{& $Action|Out-Null}catch{$denied=$true};Assert $denied 'Expected denied recovery'}
$script:calls=@();$script:fail='';$script:probe=$false
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){
 if(-not $script:probe){$script:calls+=$Action}
 if($Action -eq $script:fail){throw 'Fixture failure'}
 if($Action -eq 'Export'){
  Denied {Assert-TestVmGrant $Context.VmId $Context.ReservationPath $Context.Token $Context.Generation $Context.CheckpointId}
  Denied {& "$PSScriptRoot\Checkpoint-TestVm.ps1" -VmId $Context.VmId -BaselineCheckpointId $Context.CheckpointId -ReservationPath $Context.ReservationPath -Token $Context.Token -Generation $Context.Generation -RunCheckpointName fixture}
  $script:probe=$true
  try {
   $probeOutput=Join-Path $root ([guid]::NewGuid().ToString('N'))
   $deniedRun=Invoke-TestVmRun -ScenarioPath $scenario -PayloadPath $payload -CheckpointName fixture -VmName narya-test-fixture -VmId $Context.VmId -Credential $credential -ArtifactsPath $probeOutput -GuestOnly -ReservationPath $Context.ReservationPath -Token $Context.Token -Generation $Context.Generation -VerifyBaseline {$true} -WarningAction SilentlyContinue
   Assert ($deniedRun.ExitCode -ne 0 -and -not (Test-Path -LiteralPath $probeOutput)) 'Return-only grant denies actual scenario entry before staging'
  } finally {$script:probe=$false}
 }
 if($Action -eq 'Restore' -and $case -like 'Pre*'){
  $matching=@(Get-ChildItem $root -Recurse -Filter 'prestage-return-*.json' -File | ForEach-Object {Get-Content -LiteralPath $_.FullName -Raw|ConvertFrom-Json} | Where-Object {$_.vm_id -eq [string]$Context.VmId})
  Assert ($matching.Count -eq 1 -and $matching[0].scenario_ran -eq $false) 'Verified preflight receipt exists before Restore'
  if($case -eq 'PrePresent'){
   $preserved=@($matching[0].sources|Where-Object {$_.source_path -eq $markerEvidence})
   Assert ($preserved.Count -eq 1 -and (Get-FileHash -LiteralPath $preserved[0].export_path).Hash -eq $record.marker_evidence_hash) 'Existing marker bytes preserved before Restore'
  }
 }
 if($Action -eq 'Inspect'){return @{Id=$Context.VmId;CheckpointId=$script:fakeBaseline;State='Running';Name='narya-test-fixture'}}
}
function Protect-Record($Path){
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
 $acl=[Security.AccessControl.FileSecurity]::new();$acl.SetOwner($sid);$acl.SetAccessRuleProtection($true,$false)
 foreach($identity in @($sid.Value,'S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($identity),'FullControl','Allow'))}
 [IO.File]::SetAccessControl($Path,$acl)
}
try {
 # Observe a real, disposable process identity and its exit; absence alone is not the fixture evidence.
 $holder=Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile -NonInteractive -Command Start-Sleep -Seconds 1' -PassThru
 $holderPid=$holder.Id;$holderStart=$holder.StartTime.ToUniversalTime().ToString('o');$holder.WaitForExit()
 New-Item -ItemType Directory -Path $root -Force|Out-Null
 $scenario=Join-Path $root 'scenario.ps1';'exit 0'|Set-Content $scenario
 $payload=Join-Path $root 'payload.bin';'fixture'|Set-Content $payload
 $credential=[pscredential]::new('fixture',(ConvertTo-SecureString 'fixture' -AsPlainText -Force))
 foreach($case in @('Blocked','Expired','FailedExport','FalseVerifier','PreAbsent','PrePresent','PreExportFail','PreReadbackFail')){
  $script:calls=@();$script:fail=''
  $id=[guid]::NewGuid();$baseline=[guid]::NewGuid();$script:fakeBaseline=$baseline
  $g=New-TestVmReservation $id $baseline fixture/repo 402 fixture $case ([datetime]::UtcNow.AddHours(1))
  $v=Read-TestVmLease $g.ReservationPath
  if($case -eq 'Expired'){$v.expires_utc=[datetime]::UtcNow.AddMinutes(-1).ToString('o')}elseif($case -notlike 'Pre*'){$v.state='Blocked'}
  Write-TestVmLease $g.ReservationPath $v
  $journal=Join-Path $root "$id.json";Write-TestVmJournal $journal @{State='Dirty';CheckpointId=[string]$baseline}
  $evidence=Join-Path $root "$id.evidence.json";'fixture observed evidence'|Set-Content -LiteralPath $evidence
  $recordPath=Join-Path $root "$id.reconciliation.json"
  $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  $context=@{VmId=$id;CheckpointId=$baseline;ArtifactsPath=$root}
  $record=@{version=1;authority_ref='fixture-only-human-approved-return-reference';runner_sid=$sid;observer_sid=$sid;intent='CheckedReturn';host_id=$env:COMPUTERNAME;vm_id=[string]$id;baseline_checkpoint_id=[string]$baseline;generation=$g.Generation;owner_repo='fixture/repo';issue='402';session='fixture';run=$case;lease_state=$v.state;authority_expires_utc=[datetime]::UtcNow.AddMinutes(15).ToString('o');observed_utc=[datetime]::UtcNow.ToString('o');prior_operation='fixture interrupted operation';holder_pid=$holderPid;holder_started_utc=$holderStart;holder_state='Terminated';termination_evidence='fixture parent witnessed child exit';guest_state='Running';journal_hash=(Get-FileHash $journal).Hash;artifacts_path=$root;evidence_path=$evidence;evidence_hash=(Get-FileHash $evidence).Hash}
  $isPre=$case -like 'Pre*'
  $context.ReturnEvidenceMode='PreStaging';$context.ValidatedPreStagingEvidence=@{Forged=$true}
  if($isPre){
   $record.return_mode='PreStaging';$record.stage='BeforeStaging';$record.owned_marker_path='C:\owned-marker-'+$case+'.json'
   $prePath=Join-Path $root "$id.preflight.json";$markerPath=Join-Path $root "$id.marker-observation.json"
   $identity=@{host_id=$env:COMPUTERNAME;vm_id=[string]$id;baseline_checkpoint_id=[string]$baseline;generation=$g.Generation;run=$case;observed_utc=[datetime]::UtcNow.ToString('o')}
   $pre=$identity.Clone();$pre.stage='BeforeStaging';$pre.staging_started=$false;$pre.exception_class='RuntimeException';$pre.error_id='HostPreflightFailure'
   $pre|ConvertTo-Json|Set-Content -LiteralPath $prePath;Protect-Record $prePath
   $marker=$identity.Clone();$marker.source='OwnedGuestRead';$marker.marker_state=if($case -eq 'PrePresent'){'Present'}else{'Absent'};$marker.marker_path=$record.owned_marker_path
   if($case -eq 'PrePresent'){
    $markerEvidence=Join-Path $root "$id.marker-evidence.json";'owned fixture marker'|Set-Content $markerEvidence;Protect-Record $markerEvidence
    $record.marker_evidence_path=$markerEvidence;$record.marker_evidence_hash=(Get-FileHash $markerEvidence).Hash;$marker.content_sha256=$record.marker_evidence_hash
   }
   $marker|ConvertTo-Json|Set-Content -LiteralPath $markerPath;Protect-Record $markerPath
   $record.preflight_evidence_path=$prePath;$record.preflight_evidence_hash=(Get-FileHash $prePath).Hash;$record.marker_observation_path=$markerPath;$record.marker_observation_hash=(Get-FileHash $markerPath).Hash
  }
  $record|ConvertTo-Json|Set-Content -LiteralPath $recordPath;Protect-Record $recordPath
  $parameters=@{VmId=$id;BaselineCheckpointId=$baseline;ReservationPath=$g.ReservationPath;Token=$g.Token;Generation=$g.Generation;OwnerRepo='fixture/repo';Issue='402';Session='fixture';Run=$case;ReconciliationPath=$recordPath;ApprovedRecordHash=(Get-FileHash $recordPath).Hash;ApprovedAuthorityRef=$record.authority_ref;ExpiresUtc=[datetime]::UtcNow.AddMinutes(10);Context=$context;VerifyBaseline={param($c)$true};TimeoutSeconds=5}
  $priorHash=(Get-FileHash $g.ReservationPath).Hash
  foreach($key in @('Token','Generation','OwnerRepo','ApprovedAuthorityRef','ApprovedRecordHash')){
   $bad=$parameters.Clone();$bad[$key]=if($key -eq 'Generation'){999}elseif($key -eq 'ApprovedRecordHash'){'0'*64}else{'wrong'}
   Denied {Resume-TestVmReturn @bad}
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Rejected authority cannot mutate lease'
  }
  foreach($holderState in @('Live','Ambiguous')){
   $badRecord=$record.Clone()
   if($holderState -eq 'Live'){$badRecord.holder_pid=$PID;$badRecord.holder_started_utc=(Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o')}else{$badRecord.holder_state='Unknown'}
   $badRecord|ConvertTo-Json|Set-Content -LiteralPath $recordPath
   $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   Denied {Resume-TestVmReturn @bad}
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Live or ambiguous holder cannot mutate lease'
  }
  $record|ConvertTo-Json|Set-Content -LiteralPath $recordPath
  $parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
  if($isPre){
   $ordinary=$record.Clone();$ordinary.Remove('return_mode');$ordinary|ConvertTo-Json|Set-Content $recordPath
   $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Unexpired Reserved requires explicit PreStaging authority'
   $record|ConvertTo-Json|Set-Content $recordPath
   $unknown=$marker.Clone();$unknown.marker_state='Unknown';$unknown|ConvertTo-Json|Set-Content -LiteralPath $markerPath
   $badRecord=$record.Clone();$badRecord.marker_observation_hash=(Get-FileHash $markerPath).Hash;$badRecord|ConvertTo-Json|Set-Content $recordPath
   $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Unknown guest marker cannot renew ownership'
   $marker|ConvertTo-Json|Set-Content $markerPath
   $record|ConvertTo-Json|Set-Content $recordPath;$parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   $badRecord=$record.Clone();$badRecord.preflight_evidence_path=Join-Path $root 'absent.json';$badRecord|ConvertTo-Json|Set-Content $recordPath
   $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Missing preflight evidence cannot renew ownership'
   $record|ConvertTo-Json|Set-Content $recordPath;$parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
  }
  if($case -eq 'PreExportFail'){
   $artifactFile=Join-Path $root 'not-an-artifact-directory';'fixture'|Set-Content $artifactFile
   $context.ArtifactsPath=$artifactFile;$record.artifacts_path=$artifactFile;$record|ConvertTo-Json|Set-Content $recordPath;$parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
  }
  if($case -eq 'PreReadbackFail'){
   function Get-FileHash {param([string]$Path,[string]$LiteralPath,[string]$Algorithm='SHA256')
    $target=if($LiteralPath){$LiteralPath}else{$Path}
    $actualHash=Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $target -Algorithm $Algorithm
    if((Split-Path $target -Leaf) -like 'prestage-return-*.json'){$actualHash.Hash='0'*64};$actualHash
   }
  }
  if($case -eq 'FailedExport'){$script:fail='Export'}
  if($case -eq 'FalseVerifier'){$parameters.VerifyBaseline={param($c)$false}}
  if($case -in @('FailedExport','FalseVerifier','PreExportFail','PreReadbackFail')){
   Denied {Resume-TestVmReturn @parameters}
   $held=Read-TestVmLease $g.ReservationPath
   Assert ($held.state -eq 'Blocked' -and $held.token -ceq $g.Token -and $held.generation -eq $g.Generation -and $held.grant_scope -eq 'ReturnOnly') 'Failure retains original return-only holder'
   Denied {New-TestVmReservation $id $baseline other/repo 402 other next ([datetime]::UtcNow.AddHours(1))}
   Denied {Assert-TestVmGrant $id $g.ReservationPath $g.Token $g.Generation $baseline}
   Denied {& "$PSScriptRoot\Checkpoint-TestVm.ps1" -VmId $id -BaselineCheckpointId $baseline -ReservationPath $g.ReservationPath -Token $g.Token -Generation $g.Generation -RunCheckpointName fixture}
   if($case -in @('PreExportFail','PreReadbackFail')){Assert (@($script:calls|Where-Object {$_ -in @('Restore','Ready')}).Count -eq 0) 'Failed host export prevents guest return mutations'}
   if($case -eq 'FailedExport'){Assert (($script:calls -join ',') -eq 'Inspect,Export') 'Failed export prevents restore'}
  }else{
   Resume-TestVmReturn @parameters
   Assert ((Get-TestVmReservation $id).state -eq 'Available') 'Checked recovery releases only after verifier'
   if($isPre){
    Assert (((@($script:calls | Where-Object {$_ -ne 'Inspect'})) -join ',') -eq 'Restore,Ready') 'Protected host export replaces only approved pre-staging export'
    $receipts=@(Get-ChildItem $root -Recurse -Filter 'prestage-return-*.json' -File)
    Assert ($receipts.Count -gt 0) 'Genuine pre-staging export receipt exists'
   }else{Assert (($script:calls -join ',') -eq 'Inspect,Export,Restore,Ready') 'Public Context flag cannot bypass ordinary guest Export'}
  }
  if($case -eq 'PreReadbackFail'){Remove-Item Function:\Get-FileHash}
 }
 Write-Host 'PASS Blocked/expired checked return, bound authority denial, failed return retention and return-only guards'
} finally {
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-recovery-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
