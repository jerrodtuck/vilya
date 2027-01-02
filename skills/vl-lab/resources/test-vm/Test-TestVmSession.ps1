# Early fake lifecycle through the real lease/checked-return/typed-result boundaries.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.SessionPlan.ps1"
. "$PSScriptRoot\TestVm.SessionIO.ps1"
. "$PSScriptRoot\TestVm.SessionEngine.ps1"
. "$PSScriptRoot\TestVm.SessionContinuation.ps1"
$root=Join-Path $env:TEMP ('vilya-session-'+[guid]::NewGuid().ToString('N'))
New-TestVmSessionDirectory $root
function Assert($condition,$message){if(-not $condition){throw $message}}
function Get-TestVmStateRoot {$script:stateRoot}
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]1TB}} # #424 gate: fake measurement, ample space
function Assert-TestVmSessionSupervision($State){if($script:lost){throw 'Fake supervision lost'}}
function Test-TestVmSessionSupervision($State){-not $script:lost}
function New-TestVmSessionCheckpoint($Plan,$Grant){$script:checkpoints++}
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){
 $script:calls+=$Action
 if($Action -eq 'Inspect'){return @{Id=[guid]$script:plan.VmId;CheckpointId=[guid]$script:plan.BaselineCheckpointId;State='Running'}}
 if($Action -eq 'Execute'){return 0}
 if($Action -eq 'Export' -and $script:exportFail){throw 'Fake export failure'}
}
function Invoke-TestVmOperation($Action,$Context,$TimeoutSeconds){Invoke-TestVmOperationLocked $Action $Context $TimeoutSeconds}
function Invoke-TestVmRun {
 param($NamePrefix,$ContinuationScenarioPath,$ScenarioPath,$PayloadPath,$CheckpointName,$VmName,$VmId,$ResetPolicy,$KeepOnFailure,$Credential,$ArtifactsPath,$BuildId,$BootTimeoutSeconds,$ScenarioTimeoutSeconds,$OperationTimeoutSeconds,$GuestOnly,$ReservationPath,$Token,$Generation,$VerifyBaseline,$NetworkRequest)
 $script:seenRequest=$NetworkRequest
 $script:seenPrefix=$NamePrefix
 $script:runs++;Assert ($ResetPolicy -eq 'Never') 'Scenario must not invalidate product preflight with reset'
 New-TestVmSessionDirectory $ArtifactsPath
 Write-TestVmSessionJson (Join-Path $ArtifactsPath 'public-result.json') @{Fixture=$true}
 # #427: guest results with the documented room below results: a file path of 99 characters and a folder path of 87.
 if($script:longResults){
  $results=Join-Path $ArtifactsPath 'results';$deep=Join-Path $results ('d'*87);New-Item -ItemType Directory -Path $deep -Force|Out-Null
  foreach($file in @((Join-Path $results (('f'*95)+'.txt')),(Join-Path $deep 'a.txt'))){[IO.File]::WriteAllText($file,'fixture');Protect-TestVmSessionFile $file}
 }
 $guest='C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')
 Write-TestVmJournal (Join-Path $script:stateRoot "$VmId.json") @{State='Dirty';RunId=(Split-Path $guest -Leaf);CheckpointId=[string]$script:plan.BaselineCheckpointId;Artifacts=$ArtifactsPath}
 if($script:lostAfterRun){$script:lost=$true}
 [pscustomobject]@{GuestRoot=$guest;TestExitCode=0;ExitCode=0;Export='Succeeded';Diagnostics='Succeeded';FailureStage=$script:failureStage}
}
try{
 foreach($case in @('Success','Refusal','ExportFailure','SupervisionLoss','TerminalDiscrepancy','ContinuationSuccess','ContinuationDeadline','RefusalAtLimit','ContinuationAtLimit','NetworkRefused','ContinuationNetworkStop')){
  $script:seenRequest=$null;$script:failureStage=$(if($case -eq 'ContinuationNetworkStop'){'Network'}else{$null})
  Remove-Item -LiteralPath (Get-TestVmLabSettingsPath) -Force -ErrorAction SilentlyContinue
  $caseRoot=Join-Path $root $case;New-TestVmSessionDirectory $caseRoot
  $script:stateRoot=Join-Path $caseRoot 'state';$script:calls=@();$script:runs=0;$script:seenPrefix='NotCalled';$script:checkpoints=0;$script:lost=$false;$script:lostAfterRun=$case -eq 'SupervisionLoss';$script:exportFail=$case -eq 'ExportFailure';$script:longResults=$case -eq 'ContinuationAtLimit'
  # #427: the AtLimit cases use a plan artifacts path of exactly the session limit.
  $sessionLimit=Get-TestVmArtifactsPathLimit Session;$artifacts=Join-Path $caseRoot 'artifacts'
  if($case -like '*AtLimit'){
   Assert ($caseRoot.Length -lt $sessionLimit-1) "The test base folder has $($caseRoot.Length) characters; the path-limit cases need fewer than $($sessionLimit-1)."
   $artifacts=Join-Path $caseRoot ('p'*($sessionLimit-$caseRoot.Length-1))
  }
  $vm=[guid]::NewGuid();$baseline=[guid]::NewGuid();$credentialPath=Join-Path $caseRoot 'credentials/fixture.bin'
  Save-TestVmCredentialFile $credentialPath ([pscredential]::new('lab-admin',(ConvertTo-SecureString fixture -AsPlainText -Force))) $vm
  $probe=Join-Path $caseRoot 'probe.ps1';$verifier=Join-Path $caseRoot 'verifier.ps1';$scenario=Join-Path $caseRoot 'scenario.ps1'
  $eligible=if($case -like 'Refusal*'){'$false'}else{'$true'}
  $probeText='param($Context); . ''{0}''; $p=Join-Path $Context.ArtifactsPath ''eligibility.json''; Write-TestVmSessionJson $p @{{Fixture=$true}}; [pscustomobject]@{{Eligible={1};ReasonCode=''FixturePolicy'';ObservedUtc=[datetime]::UtcNow.ToString(''o'');EvidencePath=$p;EvidenceHash=(Get-FileHash $p).Hash}}' -f (Join-Path $PSScriptRoot 'TestVm.SessionIO.ps1'),$eligible
  [IO.File]::WriteAllText($probe,$probeText);Protect-TestVmSessionFile $probe
  'param($Context); $true'|Set-Content $verifier;Protect-TestVmSessionFile $verifier
  'param($PayloadPath,$ResultsPath,$SecretsPath); exit 0'|Set-Content $scenario;Protect-TestVmSessionFile $scenario
  $script:plan=[pscustomobject]@{HostId=$env:COMPUTERNAME;VmId=[string]$vm;VmName='narya-test-fixture';NamePrefix='narya-test-';BaselineCheckpointId=[string]$baseline;BaselineCheckpointName='fixture';OwnerRepo='fixture/repo';Issue='402';SessionId=$case;RunId=$case;ArtifactsPath=$artifacts;DeadlineUtc=[datetime]::UtcNow.AddMinutes(10).ToString('o');ExpiresUtc=[datetime]::UtcNow.AddMinutes(15).ToString('o');PreflightTimeoutSeconds=10;ScenarioTimeoutSeconds=10;OperationTimeoutSeconds=5;BootTimeoutSeconds=10;ReturnTimeoutSeconds=30;ScenarioPhaseTimeoutSeconds=30;AuthorityRef='fixture-only';ReturnAuthorityRef='fixture-only';GuestConsentAuthorityRef='fixture-only';CredentialPath=$credentialPath;PreflightPath=$probe;PreflightHash=(Get-FileHash $probe).Hash;VerifierPath=$verifier;VerifierHash=(Get-FileHash $verifier).Hash;ScenarioPath=$scenario;ScenarioHash=(Get-FileHash $scenario).Hash;PayloadPath=$caseRoot;CheckpointName='fixture-run';BuildId='fixture'}
  if($case -like 'Continuation*'){
   $continuation=Join-Path $caseRoot 'continuation-probe.ps1'
   $after=if($case -eq 'ContinuationDeadline'){'RestartRequired'}else{'Continue'}
   $body='param($Context); . ''{0}''; $p=Join-Path $Context.ArtifactsPath ''continuation.json''; Write-TestVmSessionJson $p @{{Fixture=$true}}; [pscustomobject]@{{Disposition=$(if($Context.Stage -eq ''AfterFirstExport''){{''RestartRequired''}}else{{''{1}''}});ReasonCode=''FixtureRestart'';ObservedUtc=[datetime]::UtcNow.ToString(''o'');EvidencePath=$p;EvidenceHash=(Get-FileHash $p).Hash}}' -f (Join-Path $PSScriptRoot 'TestVm.SessionIO.ps1'),$after
   [IO.File]::WriteAllText($continuation,$body);Protect-TestVmSessionFile $continuation
   foreach($entry in @{ContinuationProbePath=$continuation;ContinuationProbeHash=(Get-FileHash $continuation).Hash;ContinuationScenarioPath=$scenario;ContinuationScenarioHash=(Get-FileHash $scenario).Hash;MaxContinuationCount=1;RestartDeadlineUtc=[datetime]::UtcNow.AddSeconds($(if($case -eq 'ContinuationDeadline'){2}else{30})).ToString('o');ContinuationAttendanceRef='fixture-only'}.GetEnumerator()){$script:plan|Add-Member -NotePropertyName $entry.Key -NotePropertyValue $entry.Value}
  }
  # #436: a networked plan. Only the slot of ContinuationNetworkStop has the network setting.
  if($case -like '*Network*'){
   $script:plan|Add-Member -NotePropertyName Network -NotePropertyValue ([pscustomobject]@{request='https://example.invalid/ask'})
   Write-TestVmFixtureSettings -VmId $vm -BaselineId $baseline
   if($case -eq 'ContinuationNetworkStop'){
    $settingsPath=Get-TestVmLabSettingsPath;$data=Get-Content -LiteralPath $settingsPath -Raw|ConvertFrom-Json
    $data.slots[0]|Add-Member -NotePropertyName network -NotePropertyValue @{switch_name='fixture-isolated'}
    $data|Add-Member -NotePropertyName internet_probe_targets -NotePropertyValue @('192.0.2.1:443')
    $data|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $settingsPath -Encoding UTF8
    Write-TestVmLabCheckRecord $settingsPath (Read-TestVmLabSettings $settingsPath).Sha256
   }
  }
  New-TestVmSessionDirectory $script:plan.ArtifactsPath
  $state=[pscustomobject]@{Plan=$script:plan;PlanHash=('1'*64);ControllerId=[guid]::NewGuid().ToString();Sequence=0;Phase='Entry';HostPromptCount=0}
  if($case -eq 'TerminalDiscrepancy'){
   $original=${function:Get-TestVmSessionPredicates};$script:reads=0
   function Get-TestVmSessionPredicates($p,$g){$script:reads++;if($script:reads -eq 1){[pscustomobject]@{Field='Journal.State';Expected='Clean';Actual='StaleDirty';ObservedUtc=[datetime]::UtcNow.ToString('o');Pass=$false}}else{& $original $p $g}}
  }
  $result=Invoke-TestVmSessionLifecycle $state
  if($script:runs){Assert ($script:seenPrefix -ceq $script:plan.NamePrefix) "Frozen prefix reaches Invoke-TestVmRun unchanged; observed '$($script:seenPrefix)'"}
  switch($case){
   Success {Assert ($result.CanonicalOutcome -eq 'Completed' -and $result.CanonicalReturnSucceeded -and $result.VerificationDisposition -eq 'Verified') 'Healthy finite cycle';Assert ($script:runs -eq 1 -and $script:checkpoints -eq 1) 'Exactly one scenario/checkpoint'}
   Refusal {Assert ($result.CanonicalOutcome -eq 'PolicyRefusalReturned' -and $result.CanonicalReturnSucceeded -and $script:runs -eq 0 -and $script:checkpoints -eq 0) 'Unstarted policy refusal must checked-return without staging';Assert ($script:calls -notcontains 'Export') 'Unstarted export is genuine host evidence, not fabricated guest export'}
   ExportFailure {Assert (-not $result.CanonicalReturnSucceeded -and $script:calls -notcontains 'Restore') 'Failed export preserves unavailable owner and evidence'}
   SupervisionLoss {Assert (-not $result.CanonicalReturnSucceeded -and $script:calls -notcontains 'Restore') 'Lost supervision cannot take over or reset'}
   NetworkRefused {Assert ($result.CanonicalOutcome -eq 'AdmissionFailed' -and $script:runs -eq 0 -and $script:checkpoints -eq 0 -and -not (Test-Path -LiteralPath (Get-TestVmLeasePath $vm))) "A network request on a slot without the setting stops before the reservation; observed $($result.CanonicalOutcome)"}
   ContinuationNetworkStop {Assert ($script:seenRequest -ceq 'https://example.invalid/ask' -and $result.CanonicalReturnSucceeded -and $result.ContinuationCount -eq 0 -and $script:calls -notcontains 'Execute') "The plan request reaches the run, and a network stop runs no continuation; observed $($result.CanonicalOutcome)"}
   ContinuationSuccess {Assert ($result.CanonicalReturnSucceeded -and $result.ContinuationCount -eq 1 -and @($script:calls|Where-Object {$_ -eq 'Execute'}).Count -eq 1 -and $script:runs -eq 1 -and $script:checkpoints -eq 1) 'One declared continuation Execute without staging or Invoke replay'}
   RefusalAtLimit {Assert ($script:plan.ArtifactsPath.Length -eq $sessionLimit -and $result.CanonicalOutcome -eq 'PolicyRefusalReturned' -and $result.CanonicalReturnSucceeded -and (Get-TestVmReservation $vm).state -eq 'Available') "At exactly the session limit the internal unstarted return completes; observed $($result.CanonicalOutcome)"}
   ContinuationAtLimit {
    Assert ($script:plan.ArtifactsPath.Length -eq $sessionLimit -and $result.CanonicalReturnSucceeded -and $result.ContinuationCount -eq 1) "At exactly the session limit the first export and the return complete; observed $($result.CanonicalOutcome)"
    $firstExport=Join-Path $script:plan.ArtifactsPath 'first-export\results';$longFile=Join-Path $firstExport (('f'*95)+'.txt');$deepFile=Join-Path $firstExport (('d'*87)+'\a.txt')
    Assert ($longFile.Length -eq 259 -and (Split-Path $deepFile).Length -eq 247 -and (Test-Path -LiteralPath $longFile -PathType Leaf) -and (Test-Path -LiteralPath $deepFile -PathType Leaf)) 'The documented room below results fits the first export: a file path of 99 characters and a folder path of 87'
   }
   ContinuationDeadline {Assert ($result.CanonicalReturnSucceeded -and $result.ContinuationCount -eq 0 -and $script:calls -notcontains 'Execute' -and $script:runs -eq 1) 'Restart deadline refuses continuation and checked-returns'}
   TerminalDiscrepancy {Assert ($result.CanonicalReturnSucceeded -and $result.VerificationDisposition -eq 'Reconciled' -and $result.FirstFailures[0].Actual -eq 'StaleDirty' -and $script:reads -eq 2) 'Per-field stale predicate retained without return replay';Assert (@($script:calls|Where-Object {$_ -eq 'Restore'}).Count -eq 1) 'Canonical return never repeated for caller discrepancy';Set-Item Function:Get-TestVmSessionPredicates $original}
  }
  Write-Host "PASS session $case"
 }
}finally{
 $full=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-session-*'){Remove-Item -LiteralPath $full -Recurse -Force}
}
