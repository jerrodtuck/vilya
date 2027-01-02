# Fake trusted-caller authority fixtures; no human approval or VM recovery is inferred.
# -Only runs the named cases; the default runs every case.
param([string[]]$Only)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.SessionIO.ps1"
$root=Join-Path $env:TEMP ('vilya-recovery-'+[guid]::NewGuid().ToString('N'))
function Get-TestVmStateRoot {$root}
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
# Checkpoint-TestVm.ps1 compares first; a checked file keeps each checkpoint denial below about the reservation (#500).
Write-TestVmFixtureSettings
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]1TB}} # #424 gate: fake measurement, ample space
function Assert($condition,$message){if(-not $condition){Write-Host $message;throw $message}}
function Denied([scriptblock]$Action){$denied=$false;try{& $Action|Out-Null}catch{$denied=$true};Assert $denied 'Expected denied recovery'}
function DeniedFor([scriptblock]$Action,[string]$Pattern){$message='';try{& $Action|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match $Pattern) "Expected denial matching '$Pattern'; observed '$message'"}
function Get-ExportInventory($Path){(@(Get-ChildItem -LiteralPath $Path -Recurse -Force -File|Sort-Object FullName|ForEach-Object {$_.FullName+'|'+$_.Length+'|'+(Get-FileHash -LiteralPath $_.FullName).Hash})) -join ';'}
$script:calls=@();$script:fail='';$script:probe=$false
# A ReturnOnly grant refuses an ordinary grant check, a run checkpoint and scenario entry.
function Assert-ReturnOnlyGuards($Context){
 Denied {Assert-TestVmGrant $Context.VmId $Context.ReservationPath $Context.Token $Context.Generation $Context.CheckpointId}
 DeniedFor {& "$PSScriptRoot\Checkpoint-TestVm.ps1" -VmId $Context.VmId -BaselineCheckpointId $Context.CheckpointId -ReservationPath $Context.ReservationPath -Token $Context.Token -Generation $Context.Generation -RunCheckpointName fixture} 'Reservation path mismatch|not the file that last passed the slot check'
 $script:probe=$true
 try {
  $probeOutput=Join-Path $root ([guid]::NewGuid().ToString('N'))
  $deniedRun=Invoke-TestVmRun -ScenarioPath $scenario -PayloadPath $payload -CheckpointName fixture -VmName narya-test-fixture -VmId $Context.VmId -Credential $credential -ArtifactsPath $probeOutput -GuestOnly -ReservationPath $Context.ReservationPath -Token $Context.Token -Generation $Context.Generation -VerifyBaseline {$true} -WarningAction SilentlyContinue
  Assert ($deniedRun.ExitCode -ne 0 -and -not (Test-Path -LiteralPath $probeOutput)) 'Return-only grant denies actual scenario entry before staging'
 } finally {$script:probe=$false}
}
# Unstarted refusals (#425): each one names its own message and changes no lease or VM state.
function Assert-UnstartedRefused($BadRecord,[string]$Pattern,[string]$Label,[hashtable]$BadContext){
 $BadRecord|ConvertTo-Json|Set-Content -LiteralPath $recordPath
 $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
 if($BadContext){$bad.Context=$BadContext}
 $script:calls=@()
 DeniedFor {Resume-TestVmReturn @bad} $Pattern
 Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash -and @($script:calls|Where-Object {$_ -ne 'Inspect'}).Count -eq 0) "$Label is refused before any lease or VM change"
}
function New-UnstartedObservation($Changes,[switch]$Broad){
 $values=$unstartedObservation.Clone();foreach($key in $Changes.Keys){$values[$key]=$Changes[$key]}
 $path=Join-Path $root ([guid]::NewGuid().ToString('N')+'.observation.json');$values|ConvertTo-Json|Set-Content -LiteralPath $path;Protect-Record $path
 if($Broad){$acl=Get-Acl -LiteralPath $path;$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new('S-1-5-32-545'),'Read','Allow'));[IO.File]::SetAccessControl($path,$acl)}
 $path
}
function Write-UnstartedJournal($CheckpointId){Write-TestVmJournal $journal @{State='Clean';CheckpointId=[string]$CheckpointId;Artifacts=$root};$record.journal_hash=(Get-FileHash $journal).Hash}
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){
 if(-not $script:probe){$script:calls+=$Action}
 if($Action -eq 'Restore'){$script:restored+="$($Context.VmId)|$($Context.CheckpointId)"}
 if($Action -eq $script:fail){throw 'Fixture failure'}
 if($Action -eq 'Export'){
  Assert-ReturnOnlyGuards $Context
 }
 if($Action -eq 'Restore' -and $case -like 'Unstarted*'){Assert-ReturnOnlyGuards $Context}
 if($Action -eq 'Restore' -and ($case -like 'Pre*' -or $case -like 'Unstarted*')){
  $matching=@(Get-ChildItem $root -Recurse -Filter 'prestage-return-*.json' -File | ForEach-Object {Get-Content -LiteralPath $_.FullName -Raw|ConvertFrom-Json} | Where-Object {$_.vm_id -eq [string]$Context.VmId})
  Assert ($matching.Count -eq 1 -and $matching[0].scenario_ran -eq $false) 'Verified preflight receipt exists before Restore'
  if($case -eq 'PrePresent'){
   $preserved=@($matching[0].sources|Where-Object {$_.source_path -eq $markerEvidence})
   Assert ($preserved.Count -eq 1 -and (Get-FileHash -LiteralPath $preserved[0].export_path).Hash -eq $record.marker_evidence_hash) 'Existing marker bytes preserved before Restore'
  }
 }
 if($Action -eq 'Inspect'){return @{Id=$Context.VmId;CheckpointId=$script:fakeBaseline;State=$(if($case -like 'Off*' -or $case -like 'Retained*' -or $case -like 'Unstarted*'){'Off'}else{'Running'});Name='narya-test-fixture'}}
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
 foreach($case in @('Blocked','SettingsChanged','Expired','FailedExport','FalseVerifier','PreAbsent','PrePresent','PreExportFail','PreReadbackFail','OffSuccess','OffReadyFail','OffExportFail','OffInterval','Retained','RetainedChanged','RetainedVerifier','RetainedBroadAcl','RetainedReceiptSwap','Unstarted','UnstartedRefusals','UnstartedAtLimit','UnstartedFalseVerifier','UnstartedRestoreFail','UnstartedReadyFail')|Where-Object {-not $Only -or $_ -in $Only}){
  $script:calls=@();$script:fail='';$script:restored=@()
  $id=[guid]::NewGuid();$baseline=[guid]::NewGuid();$script:fakeBaseline=$baseline
  $g=New-TestVmReservation $id $baseline fixture/repo 402 fixture $case ([datetime]::UtcNow.AddHours(1))
  $v=Read-TestVmLease $g.ReservationPath
  if($case -eq 'Expired'){$v.expires_utc=[datetime]::UtcNow.AddMinutes(-1).ToString('o')}elseif($case -notlike 'Pre*'){$v.state='Blocked'}
  Write-TestVmLease $g.ReservationPath $v
  $journal=Join-Path $root "$id.json";Write-TestVmJournal $journal @{State='Dirty';CheckpointId=[string]$baseline}
  $isUnstarted=$case -like 'Unstarted*'
  if($isUnstarted){Write-TestVmJournal $journal @{State='Clean';CheckpointId=[string]$baseline;Artifacts=$root}}
  $evidence=Join-Path $root "$id.evidence.json";'fixture observed evidence'|Set-Content -LiteralPath $evidence
  $recordPath=Join-Path $root "$id.reconciliation.json"
  $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  $artifacts=$root;$limit=Get-TestVmArtifactsPathLimit Context
  Assert ($root.Length -lt $limit-1) "The test base folder has $($root.Length) characters; the path-limit case needs fewer than $($limit-1)."
  if($case -eq 'UnstartedAtLimit'){$artifacts=Join-Path $root ('p'*($limit-$root.Length-1))}
  $context=@{VmId=$id;CheckpointId=$baseline;ArtifactsPath=$artifacts}
  $record=@{version=1;authority_ref='fixture-only-human-approved-return-reference';runner_sid=$sid;observer_sid=$sid;intent='CheckedReturn';host_id=$env:COMPUTERNAME;vm_id=[string]$id;baseline_checkpoint_id=[string]$baseline;generation=$g.Generation;owner_repo='fixture/repo';issue='402';session='fixture';run=$case;lease_state=$v.state;authority_expires_utc=[datetime]::UtcNow.AddMinutes(15).ToString('o');observed_utc=[datetime]::UtcNow.ToString('o');prior_operation='fixture interrupted operation';holder_pid=$holderPid;holder_started_utc=$holderStart;holder_state='Terminated';termination_evidence='fixture parent witnessed child exit';guest_state='Running';journal_hash=(Get-FileHash $journal).Hash;artifacts_path=$artifacts;evidence_path=$evidence;evidence_hash=(Get-FileHash $evidence).Hash}
  $isPre=$case -like 'Pre*'
  $context.RecoverExistingGuestFromOff=$true;$context.ValidatedExistingGuestReturn=@{Forged=$true}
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
  # A retained export: slot Off, already restored, original export frozen with a manifest (#410 item 1).
  $isRetained=$case -like 'Retained*'
  if($isRetained){
   $leaf=[guid]::NewGuid().ToString('N');$context.GuestRoot='C:\ProgramData\NaryaTestRuns\'+$leaf;$record.guest_state='Off'
   Write-TestVmJournal $journal @{State='Dirty';CheckpointId=[string]$baseline;RunId=$leaf;Artifacts=$root};$record.journal_hash=(Get-FileHash $journal).Hash
   $exportRoot=Join-Path $root ([guid]::NewGuid().ToString('N'));New-TestVmSessionDirectory $exportRoot
   $runFile=Join-Path $exportRoot 'run.json';$finished=[datetime]::UtcNow.AddSeconds(-2).ToString('o')
   @{VmId=[string]$id;CheckpointId=[string]$baseline;GuestRoot=$context.GuestRoot;Export='Succeeded';Diagnostics='Succeeded';FinishedUtc=$finished}|ConvertTo-Json|Set-Content $runFile;Protect-Record $runFile
   $manifest=Join-Path $exportRoot 'manifest.json'
   @{Version=1;VmId=[string]$id;SessionId='fixture';RunId=$case;GuestRoot=$context.GuestRoot;Generation=$g.Generation;ObservedUtc=$finished;Members=@(@{RelativePath='run.json';SHA256=(Get-FileHash $runFile).Hash;Length=(Get-Item $runFile).Length})}|ConvertTo-Json -Depth 6|Set-Content $manifest;Protect-Record $manifest
   $restore=Join-Path $root "$id.restore.json"
   @{VmId=[string]$id;BaselineCheckpointId=[string]$baseline;Generation=$g.Generation;GuestRoot=$context.GuestRoot;RestoreObserved=$true;ReadyObserved=$true;ObservedUtc=[datetime]::UtcNow.AddSeconds(-1).ToString('o');VerifierDisposition='FailedOrUnverified'}|ConvertTo-Json|Set-Content $restore;Protect-Record $restore
   $record.return_mode='ExistingVerifiedExport';$record.guest_root=$context.GuestRoot;$record.export_reuse_authority_ref=$record.authority_ref;$record.export_root=$exportRoot;$record.export_manifest_path=$manifest;$record.export_manifest_hash=(Get-FileHash $manifest).Hash;$record.export_run_manifest_relative_path='run.json';$record.restore_observation_path=$restore;$record.restore_observation_hash=(Get-FileHash $restore).Hash;$record.observed_utc=[datetime]::UtcNow.ToString('o')
   $frozenInventory=Get-ExportInventory $exportRoot
  }
  $isOff=$case -like 'Off*'
  if($isOff){
   $guestLeaf=[guid]::NewGuid().ToString('N');$context.GuestRoot='C:\ProgramData\NaryaTestRuns\'+$guestLeaf
   Write-TestVmJournal $journal @{State='Dirty';CheckpointId=[string]$baseline;RunId=$guestLeaf;Artifacts=$root};$record.journal_hash=(Get-FileHash $journal).Hash
   $record.return_mode='RecoverExistingGuestFromOff';$record.guest_state='Off';$record.guest_root=$context.GuestRoot;$record.boot_purpose='RetrieveExistingEvidenceOnly';$record.boot_authority_ref=$record.authority_ref;$record.outer_timeout_seconds=60
   $startupPath=Join-Path $root "$id.startup-safety.json"
   @{host_id=$env:COMPUTERNAME;vm_id=[string]$id;baseline_checkpoint_id=[string]$baseline;generation=$g.Generation;run=$case;guest_root=$context.GuestRoot;authority_ref=$record.authority_ref;disposition='ApprovedEvidenceRetrievalOnly';observations_ref='fixture independently reviewed startup observations';no_interactive_logon=$true;no_boot_triggered_task_replay=$true;no_scenario_execution=$true;observed_utc=[datetime]::UtcNow.ToString('o')}|ConvertTo-Json|Set-Content $startupPath
   Protect-Record $startupPath;$record.startup_safety_path=$startupPath;$record.startup_safety_hash=(Get-FileHash $startupPath).Hash
  }
  if($case -eq 'OffInterval'){
   $early=[datetime]::Parse($holderStart).ToUniversalTime();$late=$early.AddMilliseconds(1);$assigned=$late.AddMilliseconds(1);$finished=$assigned.AddMilliseconds(100)
   $auditPath=Join-Path $root "$id.creation-audit.json";$armedPath=Join-Path $root "$id.armed.json";$terminalPath=Join-Path $root "$id.terminal.json"
   @{Pid=$holderPid;ExactProcessCreationUtc=$null;LowerBoundUtc=$early.ToString('o');LowerBoundEvidence='Supervisor recorded StartedUtc before child Start(); not process creation';UpperBoundUtc=$late.ToString('o');UpperBoundEvidence='Microsoft-Windows-PowerShell/Operational event 40961 record42 exact PID; startup not creation';BoundMilliseconds=1;ArmedReceiptCreationUtc=$assigned.ToString('o');NoAuditEnablementOrMutation=$true;NoRawCommandLineInspectedOrEmitted=$true}|ConvertTo-Json|Set-Content $auditPath
   @{JobAssigned=$true;StartedUtc=$early.ToString('o');ChildPid=$holderPid;MonitorPid=$PID;ArmTicks=12345;QpcFrequency=10000000}|ConvertTo-Json|Set-Content $armedPath
   @{JobAssigned=$true;ZeroDescendants=$true;JobClosed=$true;StartedUtc=$early.ToString('o');ChildPid=$holderPid;MonitorPid=$PID;ArmTicks=12345;QpcFrequency=10000000;FinishedUtc=$finished.ToString('o')}|ConvertTo-Json|Set-Content $terminalPath
   foreach($path in @($auditPath,$armedPath,$terminalPath)){Protect-Record $path}
   $record.Remove('holder_started_utc');$record.holder_creation_mode='BoundedInterval';$record.holder_creation_earliest_utc=$early.ToString('o');$record.holder_creation_latest_utc=$late.ToString('o');$record.holder_creation_audit_path=$auditPath;$record.holder_creation_audit_hash=(Get-FileHash $auditPath).Hash;$record.holder_assignment_receipt_path=$armedPath;$record.holder_assignment_receipt_hash=(Get-FileHash $armedPath).Hash;$record.holder_termination_receipt_path=$terminalPath;$record.holder_termination_receipt_hash=(Get-FileHash $terminalPath).Hash;$record.holder_powershell_event_record_id=42
   $record.holder_launch_binding=@{prior_operation=$record.prior_operation;run=$case;vm_id=[string]$id;generation=$g.Generation;assignment_receipt_hash=$record.holder_assignment_receipt_hash;termination_receipt_hash=$record.holder_termination_receipt_hash}
  }
  # Return failed before any GuestRoot (#425): Clean journal, Off guest, the session's own unstarted observation.
  if($isUnstarted){
   $record.return_mode='Unstarted';$record.stage='BeforeGuestRoot';$record.guest_state='Off'
   $productCopy=Join-Path $root "$id.product-evidence.copy";'fixture product refusal evidence'|Set-Content $productCopy;Protect-Record $productCopy
   $unstartedObservation=@{version=1;host_id=$env:COMPUTERNAME;vm_id=[string]$id;baseline_checkpoint_id=[string]$baseline;generation=$g.Generation;run=$case;stage='BeforeGuestRoot';disposition='PolicyRefusal';reason_code='FixturePolicyRefusal';product_evidence_path='C:\fixture\product-evidence.json';product_evidence_hash=(Get-FileHash $productCopy).Hash;observed_utc=[datetime]::UtcNow.ToString('o')}
   $observationPath=New-UnstartedObservation @{}
   $record.unstarted_observation_path=$observationPath;$record.unstarted_observation_hash=(Get-FileHash $observationPath).Hash
   $record.additional_evidence=@(@{path=$productCopy;hash=(Get-FileHash $productCopy).Hash})
   $unstartedVerifier={param($c) Set-Content -LiteralPath (Join-Path $c.ArtifactsPath ('verifier-guestroot-'+[string]$c.VmId+'.txt')) -Value $c.GuestRoot;$true}
  }
  $record|ConvertTo-Json|Set-Content -LiteralPath $recordPath;Protect-Record $recordPath
  $parameters=@{VmId=$id;BaselineCheckpointId=$baseline;ReservationPath=$g.ReservationPath;Token=$g.Token;Generation=$g.Generation;OwnerRepo='fixture/repo';Issue='402';Session='fixture';Run=$case;ReconciliationPath=$recordPath;ApprovedRecordHash=(Get-FileHash $recordPath).Hash;ApprovedAuthorityRef=$record.authority_ref;ExpiresUtc=[datetime]::UtcNow.AddMinutes(10);Context=$context;VerifyBaseline={param($c)$true};TimeoutSeconds=5}
  if($isUnstarted){$parameters.VerifyBaseline=$unstartedVerifier}
  $priorHash=(Get-FileHash $g.ReservationPath).Hash
  if($case -eq 'OffSuccess'){
   # #436: the return has seven bounded waits with its two disconnects. An outer bound of seven ceilings is refused.
   $record.outer_timeout_seconds=35;$record|ConvertTo-Json|Set-Content -LiteralPath $recordPath;Protect-Record $recordPath
   $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   DeniedFor {Resume-TestVmReturn @bad} 'cannot enclose evidence-only return'
   $record.outer_timeout_seconds=60;$record|ConvertTo-Json|Set-Content -LiteralPath $recordPath;Protect-Record $recordPath
   $parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
  }
  if($case -eq 'UnstartedAtLimit'){
   # #427: this case returns with a context path of exactly the limit. One character more is refused before the lock.
   # The later return with the same record proves that the record is not consumed.
   $bad=$parameters.Clone();$bad.Context=$context.Clone();$bad.Context.ArtifactsPath=$artifacts+'p';$script:calls=@()
   DeniedFor {Resume-TestVmReturn @bad} "^Artifacts path refused: length $($limit+1) is more than the limit $limit for a context artifacts path\b"
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash -and $script:calls.Count -eq 0) 'A too-long context path is refused before any lease change, record use or VM call'
  }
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
  if($case -eq 'OffInterval'){
   foreach($field in @('holder_creation_latest_utc','holder_creation_audit_path')){
    $badRecord=$record.Clone();$badRecord[$field]=if($field -eq 'holder_creation_latest_utc'){$early.AddSeconds(-1).ToString('o')}else{'missing'}
    $badRecord|ConvertTo-Json|Set-Content $recordPath;$bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
    Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Conflicting or absent interval provenance cannot boot'
   }
   $record|ConvertTo-Json|Set-Content $recordPath;$parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
  }
  if($isOff){
   foreach($field in @('boot_authority_ref','startup_safety_path')){
    $badRecord=$record.Clone();$badRecord[$field]='missing';$badRecord|ConvertTo-Json|Set-Content $recordPath
    $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
    Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Missing approved startup authority cannot boot'
   }
   $record|ConvertTo-Json|Set-Content $recordPath;$parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   $startupBytes=[IO.File]::ReadAllBytes($startupPath)
   $unsafe=Get-Content -LiteralPath $startupPath -Raw|ConvertFrom-Json;$unsafe.no_interactive_logon=$false;$unsafe|ConvertTo-Json|Set-Content $startupPath
   $badRecord=$record.Clone();$badRecord.startup_safety_hash=(Get-FileHash $startupPath).Hash;$badRecord|ConvertTo-Json|Set-Content $recordPath
   $bad=$parameters.Clone();$bad.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Unsafe or ambiguous startup proof cannot boot'
   [IO.File]::WriteAllBytes($startupPath,$startupBytes);$record|ConvertTo-Json|Set-Content $recordPath;$parameters.ApprovedRecordHash=(Get-FileHash $recordPath).Hash
   $bad=$parameters.Clone();$bad.Context=$context.Clone();$bad.Context.GuestRoot='C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')
   Denied {Resume-TestVmReturn @bad};Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Fabricated GuestRoot cannot boot'
  }
  if($case -eq 'UnstartedRefusals'){
   # U2 Dirty journal.
   Write-TestVmJournal $journal @{State='Dirty';CheckpointId=[string]$baseline;RunId=[guid]::NewGuid().ToString('N');Artifacts=$root}
   $bad=$record.Clone();$bad.journal_hash=(Get-FileHash $journal).Hash
   Assert-UnstartedRefused $bad 'Unstarted return requires a Clean journal' 'Dirty journal'
   # U3 Absent journal, and a Clean journal at a different baseline.
   Remove-Item -LiteralPath $journal
   $bad=$record.Clone();$bad.journal_hash='Absent'
   Assert-UnstartedRefused $bad 'Unstarted return refuses an absent journal' 'Absent journal'
   Write-UnstartedJournal ([guid]::NewGuid())
   Assert-UnstartedRefused $record.Clone() 'Unstarted return journal baseline mismatch' 'Journal for a different baseline'
   Write-UnstartedJournal $baseline
   # U4 A caller GuestRoot.
   $badContext=$context.Clone();$badContext.GuestRoot='C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')
   Assert-UnstartedRefused $record.Clone() 'Unstarted return refuses a caller GuestRoot' 'Caller GuestRoot' $badContext
   # U5 Record claims of a guest root, a marker or a boot, and a wrong record stage.
   foreach($field in @('guest_root','owned_marker_path','marker_observation_path','boot_purpose')){
    $bad=$record.Clone();$bad[$field]='C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')
    Assert-UnstartedRefused $bad 'Unstarted return refuses guest root, marker or boot evidence' "Record field $field"
   }
   $bad=$record.Clone();$bad.stage='BeforeStaging'
   Assert-UnstartedRefused $bad 'Unstarted return requires stage BeforeGuestRoot' 'Record stage BeforeStaging'
   # U6 Observation from a different run, stage or time, or with an unknown field.
   foreach($change in @(
    @{Label='Wrong generation';Values=@{generation=999};Pattern='Unstarted observation identity mismatch'},
    @{Label='Wrong run';Values=@{run='other-run'};Pattern='Unstarted observation identity mismatch'},
    @{Label='Wrong VM';Values=@{vm_id=[string][guid]::NewGuid()};Pattern='Unstarted observation identity mismatch'},
    @{Label='Wrong baseline';Values=@{baseline_checkpoint_id=[string][guid]::NewGuid()};Pattern='Unstarted observation identity mismatch'},
    @{Label='Wrong stage';Values=@{stage='BeforeStaging'};Pattern='Unstarted observation stage must be BeforeGuestRoot'},
    @{Label='Unknown field';Values=@{guest_root='C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')};Pattern='Unsanitized unstarted observation fields'},
    @{Label='Time before the holder';Values=@{observed_utc=[datetime]::Parse($holderStart).ToUniversalTime().AddHours(-1).ToString('o')};Pattern='Unstarted observation time invalid'},
    @{Label='Future time';Values=@{observed_utc=[datetime]::UtcNow.AddHours(1).ToString('o')};Pattern='Unstarted observation time invalid'},
    @{Label='Unknown disposition';Values=@{disposition='Completed'};Pattern='Unstarted observation disposition or reason invalid'},
    @{Label='Unsafe reason code';Values=@{reason_code='raw exception: text'};Pattern='Unstarted observation disposition or reason invalid'}
   )){
    $path=New-UnstartedObservation $change.Values
    $bad=$record.Clone();$bad.unstarted_observation_path=$path;$bad.unstarted_observation_hash=(Get-FileHash $path).Hash
    Assert-UnstartedRefused $bad $change.Pattern $change.Label
   }
   # U7 Evidence with a changed hash or a broad ACL, and too many added files.
   $path=New-UnstartedObservation @{};$bad=$record.Clone();$bad.unstarted_observation_path=$path;$bad.unstarted_observation_hash=(Get-FileHash $path).Hash
   Add-Content -LiteralPath $path -Value ' '
   Assert-UnstartedRefused $bad '^Observation changed' 'Changed observation'
   $path=New-UnstartedObservation @{} -Broad;$bad=$record.Clone();$bad.unstarted_observation_path=$path;$bad.unstarted_observation_hash=(Get-FileHash $path).Hash
   Assert-UnstartedRefused $bad 'Broad observation ACL' 'Broad observation ACL'
   $bad=$record.Clone();$bad.additional_evidence=@(@{path=$productCopy;hash='0'*64})
   Assert-UnstartedRefused $bad '^Observation changed' 'Changed added evidence'
   $bad=$record.Clone();$bad.additional_evidence=@(1..5|ForEach-Object {@{path=$productCopy;hash=(Get-FileHash $productCopy).Hash}})
   Assert-UnstartedRefused $bad 'Too many added unstarted evidence files' 'Five added evidence files'
   # U8 A healthy Reserved grant.
   $v.state='Reserved';$v.expires_utc=[datetime]::UtcNow.AddHours(1).ToString('o');Write-TestVmLease $g.ReservationPath $v
   $priorHash=(Get-FileHash $g.ReservationPath).Hash
   $bad=$record.Clone();$bad.lease_state='Reserved'
   Assert-UnstartedRefused $bad 'Ordinary healthy grant cannot be recovered' 'Healthy Reserved grant'
   continue
  }
  if($case -eq 'RetainedChanged'){
   'changed'|Set-Content $runFile
   DeniedFor {Resume-TestVmReturn @parameters} 'Retained actual member readback mismatch'
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash -and ($script:calls -join ',') -eq 'Inspect') 'Changed retained member denied before mutation'
   Remove-Item -LiteralPath $runFile
   DeniedFor {Resume-TestVmReturn @parameters} 'Retained member missing'
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash -and ($script:calls -join ',') -eq 'Inspect,Inspect') 'Missing retained member denied before mutation'
   continue
  }
  if($case -eq 'RetainedBroadAcl'){
   $broad=Get-Acl -LiteralPath $exportRoot
   $broad.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new('S-1-5-32-545'),'ReadAndExecute','ContainerInherit,ObjectInherit','None','Allow'))
   [IO.Directory]::SetAccessControl($exportRoot,$broad)
   DeniedFor {Resume-TestVmReturn @parameters} 'Retained root ACL too broad'
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash -and ($script:calls -join ',') -eq 'Inspect') 'Broad retained export ACL denied before mutation'
   continue
  }
  if($case -eq 'RetainedReceiptSwap'){
   # After the member hash check reads the run receipt, put a different valid receipt in its place (#415).
   $script:receiptSwapped=$false
   function Get-FileHash {param([string]$Path,[string]$LiteralPath,[string]$Algorithm='SHA256')
    $target=if($LiteralPath){$LiteralPath}else{$Path}
    $actualHash=Microsoft.PowerShell.Utility\Get-FileHash -LiteralPath $target -Algorithm $Algorithm
    if(-not $script:receiptSwapped -and $target -ieq $runFile){
     $script:receiptSwapped=$true
     @{VmId=[string]$id;CheckpointId=[string]$baseline;GuestRoot=$context.GuestRoot;Export='Succeeded';Diagnostics='Succeeded';FinishedUtc=[datetime]::Parse($finished).ToUniversalTime().AddSeconds(-1).ToString('o')}|ConvertTo-Json|Set-Content $runFile;Protect-Record $runFile
    };$actualHash
   }
   Denied {Resume-TestVmReturn @parameters}
   Remove-Item Function:\Get-FileHash
   Assert $script:receiptSwapped 'Receipt swap fixture ran after the member hash check'
   Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash) 'Receipt swapped after its hash check is refused before lease change'
   Assert (@($script:calls|Where-Object {$_ -eq 'Restore'}).Count -eq 0) 'Receipt swapped after its hash check cannot reach Restore'
   continue
  }
  if($case -eq 'RetainedVerifier'){$parameters.VerifyBaseline={param($c)$false}}
  if($case -eq 'OffReadyFail'){$script:fail='Ready'}
  if($case -eq 'OffExportFail'){$script:fail='Export'}
  if($case -eq 'FailedExport'){$script:fail='Export'}
  if($case -eq 'FalseVerifier'){$parameters.VerifyBaseline={param($c)$false}}
  if($case -eq 'UnstartedFalseVerifier'){$parameters.VerifyBaseline={param($c)$false}}
  if($case -eq 'UnstartedRestoreFail'){$script:fail='Restore'}
  if($case -eq 'UnstartedReadyFail'){$script:fail='Ready'}
  if($case -in @('FailedExport','FalseVerifier','PreExportFail','PreReadbackFail','OffReadyFail','OffExportFail','RetainedVerifier','UnstartedFalseVerifier','UnstartedRestoreFail','UnstartedReadyFail')){
   Denied {Resume-TestVmReturn @parameters}
   $held=Read-TestVmLease $g.ReservationPath
   Assert ($held.state -eq 'Blocked' -and $held.token -ceq $g.Token -and $held.generation -eq $g.Generation -and $held.grant_scope -eq 'ReturnOnly') 'Failure retains original return-only holder'
   Denied {New-TestVmReservation $id $baseline other/repo 402 other next ([datetime]::UtcNow.AddHours(1))}
   Denied {Assert-TestVmGrant $id $g.ReservationPath $g.Token $g.Generation $baseline}
   Denied {& "$PSScriptRoot\Checkpoint-TestVm.ps1" -VmId $id -BaselineCheckpointId $baseline -ReservationPath $g.ReservationPath -Token $g.Token -Generation $g.Generation -RunCheckpointName fixture}
   if($isOff){Assert (@($script:calls|Where-Object {$_ -eq 'Restore'}).Count -eq 0) 'Off boot/export failure cannot restore before genuine export'}
   if($case -eq 'RetainedVerifier'){
    Assert (($script:calls -join ',') -eq 'Inspect,DisconnectNetwork,Restore,DisconnectNetwork,Ready') 'Retained return reaches the verifier only after Restore and Ready'
    Assert ((Get-Content $journal -Raw|ConvertFrom-Json).State -eq 'Dirty') 'Failed retained return verifier preserves Dirty journal'
    Assert ((Get-ExportInventory $exportRoot) -ceq $frozenInventory) 'Failed retained return leaves the frozen export unchanged'
   }
   if($case -in @('PreExportFail','PreReadbackFail')){Assert (@($script:calls|Where-Object {$_ -in @('Restore','Ready')}).Count -eq 0) 'Failed host export prevents guest return mutations'}
   if($case -eq 'FailedExport'){Assert (($script:calls -join ',') -eq 'Inspect,DisconnectNetwork,Export') 'Failed export prevents restore'}
   if($isUnstarted){
    Assert ($held.recovery_record_hash -eq $parameters.ApprovedRecordHash) 'Failed unstarted return consumes its record'
    Assert ((Get-Content $journal -Raw|ConvertFrom-Json).State -eq 'Clean') 'Failed unstarted return leaves the Clean journal'
    $blockedHash=(Get-FileHash $g.ReservationPath).Hash
    DeniedFor {Resume-TestVmReturn @parameters} 'Recovery authority already consumed'
    Assert ((Get-FileHash $g.ReservationPath).Hash -eq $blockedHash) 'A consumed unstarted record cannot start a second return'
   }
  }else{
   if($case -eq 'SettingsChanged'){
    # #500: after Reserve the settings name a different VM and baseline. Resume takes its pair from the lease, not from the file.
    $otherVm=[guid]::NewGuid();$otherBaseline=[guid]::NewGuid()
    Write-TestVmFixtureSettings -VmId $otherVm -BaselineId $otherBaseline -Unchecked
    $priorHash=(Get-FileHash $g.ReservationPath).Hash
    foreach($pair in @(@{Vm=$otherVm;Baseline=$baseline;Pattern='Reservation path mismatch'},@{Vm=$id;Baseline=$otherBaseline;Pattern='Recovery ownership mismatch'})){
     $bad=$parameters.Clone();$bad.VmId=$pair.Vm;$bad.BaselineCheckpointId=$pair.Baseline
     $bad.Context=$context.Clone();$bad.Context.VmId=$pair.Vm;$bad.Context.CheckpointId=$pair.Baseline
     DeniedFor {Resume-TestVmReturn @bad} $pair.Pattern
    }
    Assert ((Get-FileHash $g.ReservationPath).Hash -eq $priorHash -and -not $script:restored.Count) 'Resume refuses a pair that the lease did not record, with no change'
    $script:calls=@()
   }
   Resume-TestVmReturn @parameters
   if($case -eq 'SettingsChanged'){
    Assert (($script:restored -join ';') -ceq "$id|$baseline") "Resume reverts only the leased VM and baseline; observed '$($script:restored -join ';')'"
    $used=(Read-TestVmLease $g.ReservationPath).lab_settings_at_return
    Assert ($used.checked -eq $false -and $used.settings_sha256 -ceq (Get-FileHash (Get-TestVmLabSettingsPath)).Hash -and $used.note -match 'not the file that passed') 'The return records the hash and says that the file is not the checked one'
    Write-TestVmFixtureSettings
   }
   Assert ((Get-TestVmReservation $id).state -eq 'Available') 'Checked recovery releases only after verifier'
   if($isRetained){
    Assert (($script:calls -join ',') -eq 'Inspect,DisconnectNetwork,Restore,DisconnectNetwork,Ready') 'Retained verified export replaces Export; Restore and Ready repeat'
    Assert ((Get-ExportInventory $exportRoot) -ceq $frozenInventory) 'Retained return leaves the frozen export inventory and hashes unchanged'
   }
   if($case -eq 'Retained'){
    # Post-recovery Reserve (#412). This regression guard passes on master by design: Reserve writes a full new record.
    $released=Read-TestVmLease $g.ReservationPath
    Assert ($released.state -eq 'Available' -and -not $released.token -and $released.grant_scope -eq 'ReturnOnly' -and $released.recovery_record_hash) 'Released lease keeps the recovery fields, as on slot 01'
    $released|Add-Member -NotePropertyName last_return_failure -NotePropertyValue 'fixture historical return failure' -Force;Write-TestVmLease $g.ReservationPath $released
    $oldGeneration=[long]$released.generation
    $next=New-TestVmReservation $id $baseline other/repo 412 other next ([datetime]::UtcNow.AddHours(1))
    $fresh=Read-TestVmLease $next.ReservationPath
    Assert ($fresh.state -eq 'Reserved' -and $next.Generation -eq $oldGeneration+1 -and $fresh.generation -eq $next.Generation) 'Reserve after recovery succeeds at the next generation'
    Assert ($next.Token -and $next.Token -cne $g.Token -and $fresh.token -ceq $next.Token -and $fresh.owner_repo -eq 'other/repo' -and $fresh.run -eq 'next') 'Reserve after recovery grants a new nonempty token to the new owner'
    foreach($field in @('grant_scope','recovery_record_hash','last_return_failure')){Assert (-not $fresh.PSObject.Properties[$field]) "Reserve after recovery drops $field"}
    $null=Assert-TestVmGrant $id $next.ReservationPath $next.Token $next.Generation $baseline
    Denied {Assert-TestVmGrant $id $next.ReservationPath $g.Token $oldGeneration $baseline}
    Denied {Assert-TestVmGrant $id $next.ReservationPath $g.Token $next.Generation $baseline}
    Denied {Assert-TestVmGrant $id $next.ReservationPath $next.Token $oldGeneration $baseline}
   }
   elseif($isOff){Assert (((@($script:calls|Where-Object {$_ -ne 'Inspect'})) -join ',') -eq 'DisconnectNetwork,Ready,Export,Restore,DisconnectNetwork,Ready') 'Off return boots only to export before restore'}
   elseif($isUnstarted){
    Assert (((@($script:calls|Where-Object {$_ -ne 'Inspect'})) -join ',') -eq 'DisconnectNetwork,Restore,DisconnectNetwork,Ready') 'Unstarted return uses host evidence in place of guest Export, then Restore and Ready'
    $receipts=@(Get-ChildItem $root -Recurse -Filter 'prestage-return-*.json' -File|ForEach-Object {Get-Content -LiteralPath $_.FullName -Raw|ConvertFrom-Json}|Where-Object {$_.vm_id -eq [string]$id})
    Assert ($receipts.Count -eq 1 -and $receipts[0].mode -ceq 'Unstarted' -and $receipts[0].stage -ceq 'BeforeGuestRoot' -and $receipts[0].scenario_ran -eq $false -and $receipts[0].marker_state -ceq 'NotCreatedByController' -and $receipts[0].disposition -ceq 'PolicyRefusal' -and $receipts[0].reason_code -ceq 'FixturePolicyRefusal' -and $receipts[0].reconciliation_hash -eq $parameters.ApprovedRecordHash) 'Unstarted receipt binds the mode, stage, disposition and record'
    Assert (@($receipts[0].sources).Count -eq 2 -and @($receipts[0].sources|Where-Object {$_.source_path -eq $productCopy}).Count -eq 1) 'Unstarted receipt preserves the observation and the added evidence'
    $verifierRoot=(Get-Content -LiteralPath (Join-Path $context.ArtifactsPath "verifier-guestroot-$id.txt") -Raw).Trim()
    Assert ($verifierRoot -cmatch '^C:\\ProgramData\\NaryaTestRuns\\[0-9a-f]{32}$' -and $verifierRoot -ceq $receipts[0].verifier_guest_root -and $receipts[0].verifier_guest_root_kind -ceq 'PlaceholderNeverStaged') 'The verifier gets the engine-made placeholder GuestRoot that the receipt names'
    $released=Read-TestVmLease $g.ReservationPath
    Assert (-not $released.token -and $released.recovery_record_hash -eq $parameters.ApprovedRecordHash -and (Get-Content $journal -Raw|ConvertFrom-Json).State -eq 'Clean') 'Unstarted return releases with an empty token and a Clean journal'
    if($case -eq 'UnstartedAtLimit'){
     # The longest engine-made path is the temporary copy: the export path + '.tmp'. At the limit it has the 259 characters that Windows accepts.
     $exports=@($receipts[0].sources|ForEach-Object {[string]$_.export_path});$longest=($exports|ForEach-Object {$_.Length}|Measure-Object -Maximum).Maximum+4
     Assert ($context.ArtifactsPath.Length -eq $limit -and @($exports|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf}).Count -eq 2 -and $longest -eq 259) "At exactly the context limit each host-evidence file is written and the longest engine-made path has 259 characters; observed $longest"
    }
   }
   elseif($isPre){
    Assert (((@($script:calls | Where-Object {$_ -ne 'Inspect'})) -join ',') -eq 'DisconnectNetwork,Restore,DisconnectNetwork,Ready') 'Protected host export replaces only approved pre-staging export'
    $receipts=@(Get-ChildItem $root -Recurse -Filter 'prestage-return-*.json' -File)
    Assert ($receipts.Count -gt 0) 'Genuine pre-staging export receipt exists'
   }else{Assert (($script:calls -join ',') -eq 'Inspect,DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready') 'Public Context flag cannot bypass ordinary guest Export'}
  }
  if($case -eq 'PreReadbackFail'){Remove-Item Function:\Get-FileHash}
 }
 Write-Host 'PASS Blocked/expired checked return, bound authority denial, failed return retention, return-only guards, unstarted return, artifacts path limit and Reserve after recovery'
} finally {
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-recovery-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
