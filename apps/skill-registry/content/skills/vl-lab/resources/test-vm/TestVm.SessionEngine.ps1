# One finite lifecycle. Product policy stays in frozen Context-only roles.
function Get-TestVmSessionContext($Plan,$Credential,[string]$ArtifactsPath) {
 @{VmId=[guid]$Plan.VmId;VmName=$Plan.VmName;CheckpointId=[guid]$Plan.BaselineCheckpointId;CheckpointName=$Plan.BaselineCheckpointName;Credential=$Credential;ArtifactsPath=$ArtifactsPath;OwnerRepo=$Plan.OwnerRepo;Issue=$Plan.Issue;SessionId=$Plan.SessionId;RunId=$Plan.RunId;DeadlineUtc=$Plan.DeadlineUtc;PhaseDeadlineUtc=$Plan.DeadlineUtc}
}
function Invoke-TestVmSessionVerifier($Plan) {
 Assert-TestVmSessionScript $Plan.VerifierPath $Plan.VerifierHash Context
 $path=$Plan.VerifierPath
 # The bounded baseline job reconstructs this fixed pinned role invocation.
 [scriptblock]::Create(('param($Context) & ''{0}'' -Context $Context' -f $path.Replace("'","''")))
}
function New-TestVmSessionCheckpoint($Plan,$Grant) {
 # The locked step of Checkpoint-TestVm.ps1, not the entry: the session compared the settings one time, before Reserve (#500).
 $m=Enter-TestVmLock ([guid]$Plan.VmId)
 try{$null=New-TestVmRunCheckpointLocked -VmId ([guid]$Plan.VmId) -BaselineCheckpointId ([guid]$Plan.BaselineCheckpointId) -ReservationPath $Grant.ReservationPath -Token $Grant.Token -Generation $Grant.Generation -RunCheckpointName $Plan.CheckpointName}
 finally{$m.ReleaseMutex();$m.Dispose()}
}
function Invoke-TestVmSessionUnstartedReturn($State,$Grant,$Context,$Eligibility) {
 $plan=$State.Plan;$m=Enter-TestVmLock $Context.VmId
 try{
  $v=Assert-TestVmGrant $Context.VmId $Grant.ReservationPath $Grant.Token $Grant.Generation $Context.CheckpointId
  $disposition=if($Eligibility.PSObject.Properties['Disposition']){$Eligibility.Disposition}else{'PolicyRefusal'}
  $path=Join-Path $plan.ArtifactsPath 'unstarted-observation.json'
  Write-TestVmSessionJson $path @{version=1;host_id=$plan.HostId;vm_id=$plan.VmId;baseline_checkpoint_id=$plan.BaselineCheckpointId;generation=$Grant.Generation;run=$plan.RunId;stage='BeforeGuestRoot';disposition=$disposition;reason_code=$Eligibility.ReasonCode;product_evidence_path=$Eligibility.EvidencePath;product_evidence_hash=$Eligibility.EvidenceHash;observed_utc=[datetime]::UtcNow.ToString('o')}
  $preflight=Read-TestVmProtectedEvidence $path (Get-FileHash -LiteralPath $path).Hash
  $evidenceCopy=Join-Path $plan.ArtifactsPath 'unstarted-product-evidence.copy'
  [IO.File]::Copy($Eligibility.EvidencePath,$evidenceCopy,$false);Protect-TestVmSessionFile $evidenceCopy
  $evidence=Read-TestVmProtectedEvidence $evidenceCopy $Eligibility.EvidenceHash
  $descriptor=[pscustomobject]@{Mode='Unstarted';Stage='BeforeGuestRoot';Disposition=$disposition;ReasonCode=$Eligibility.ReasonCode;Preflight=$preflight;Marker=$null;MarkerEvidence=$null;AdditionalEvidence=@($evidence);MarkerState='NotCreatedByController';MarkerPath=$null;ExceptionClass=$null;ErrorId=$null;AuthorityRef=$plan.ReturnAuthorityRef;RecordHash=$State.PlanHash;HostId=$plan.HostId;VmId=$plan.VmId;BaselineId=$plan.BaselineCheckpointId;Generation=$Grant.Generation;OwnerRepo=$plan.OwnerRepo;Issue=$plan.Issue;Session=$plan.SessionId;Run=$plan.RunId}
  Invoke-TestVmCheckedReturnLocked $v $Context.VmId $Context.CheckpointId $Grant.ReservationPath $Grant.Token $Grant.Generation $Context (Invoke-TestVmSessionVerifier $plan) $plan.OperationTimeoutSeconds $descriptor
 }finally{$m.ReleaseMutex();$m.Dispose()}
}
function Invoke-TestVmSessionOwnedReturn($State,$Grant,$Context) {
 $plan=$State.Plan;$m=Enter-TestVmLock $Context.VmId
 try{
  $v=Read-TestVmLease $Grant.ReservationPath
  if($v.token -cne $Grant.Token -or $v.generation -ne $Grant.Generation -or $v.session -cne $plan.SessionId -or $v.run -cne $plan.RunId -or $v.vm_id -ne $plan.VmId -or $v.baseline_checkpoint_id -ne $plan.BaselineCheckpointId){throw 'Active controller grant custody changed.'}
  if([datetime]::Parse($v.expires_utc).ToUniversalTime() -le [datetime]::UtcNow){throw 'Expired active controller grant cannot be renewed implicitly.'}
  # Below the return minimum, refuse before any lease write (#424).
  $freeSpace=Assert-TestVmFreeSpace $Context.VmId Return
  if($v.state -eq 'Blocked'){
   if(-not $plan.PSObject.Properties['RecoveryAuthorityRef'] -or -not $plan.RecoveryAuthorityRef){throw 'Active failed-run recovery authority absent.'}
   $identity=Invoke-TestVmOperationLocked Inspect $Context $plan.OperationTimeoutSeconds
   if($identity.State -ne 'Running'){throw 'Active recovery cannot infer Off-state boot authority.'}
   $v|Add-Member -NotePropertyName grant_scope -NotePropertyValue ReturnOnly -Force
   $v.state='Returning';Write-TestVmLease $Grant.ReservationPath $v
  }
  $null=Assert-TestVmGrant $Context.VmId $Grant.ReservationPath $Grant.Token $Grant.Generation $Context.CheckpointId -ReturnOperation
  Invoke-TestVmCheckedReturnLocked $v $Context.VmId $Context.CheckpointId $Grant.ReservationPath $Grant.Token $Grant.Generation $Context (Invoke-TestVmSessionVerifier $plan) $plan.OperationTimeoutSeconds -CheckedFreeSpace $freeSpace
 }finally{$m.ReleaseMutex();$m.Dispose()}
}
function Get-TestVmSessionPredicates($Plan,$Grant) {
 $observed=[datetime]::UtcNow.ToString('o');$values=@()
 try{
  $lease=Get-TestVmReservation ([guid]$Plan.VmId)
  $journal=Get-Content -LiteralPath (Join-Path (Get-TestVmStateRoot) "$($Plan.VmId).json") -Raw|ConvertFrom-Json
  $vm=Invoke-TestVmOperation Inspect @{VmId=[guid]$Plan.VmId;VmName=$Plan.VmName;CheckpointName=$Plan.BaselineCheckpointName} $Plan.OperationTimeoutSeconds
  foreach($entry in @(@('Lease.State','Available',$lease.state),@('Lease.Generation',[long]$Grant.Generation,[long]$lease.generation),@('Journal.State','Clean',$journal.State),@('Journal.CheckpointId',$Plan.BaselineCheckpointId,[string]$journal.CheckpointId),@('VM.Id',$Plan.VmId,[string]$vm.Id),@('VM.State','Running',$vm.State))){$values+=[pscustomobject]@{Field=$entry[0];Expected=$entry[1];Actual=$entry[2];ObservedUtc=$observed;Pass=($entry[1] -ceq $entry[2])}}
 }catch{$values+=[pscustomobject]@{Field='CurrentState.Read';Expected='Successful';Actual='Unavailable';ObservedUtc=$observed;Pass=$false}}
 $values
}
# vilya-size-exception: one ordered session lifecycle with one terminal record. #436 added the network
# request check and the request parameter, which belong at these two points of the order.
function Invoke-TestVmSessionLifecycle($State) {
 $plan=$State.Plan;$grant=$null;$context=$null;$run=$null;$returnAttempted=$false;$returned=$false;$scenarioStarted=$false;$eligibility=$null
 $terminal=[ordered]@{ControllerId=$State.ControllerId;VmId=$plan.VmId;SessionId=$plan.SessionId;RunId=$plan.RunId;Pid=$PID;CanonicalOutcome='NotStarted';CanonicalReturnSucceeded=$false;GrantGeneration=$null;OriginalError=$null;VerificationDisposition='NotObserved';Predicates=@();FirstFailures=@();ContinuationCount=0;GuestPromptCount='ProductOwned';HostPromptCount=$State.HostPromptCount}
 try{
  Assert-TestVmSessionSupervision $State
  Set-TestVmSessionPhase $State Entry $plan.BootTimeoutSeconds
  $credentialPath=if($plan.PSObject.Properties['CredentialPath']){$plan.CredentialPath}else{Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$($plan.VmId).bin"}
  $credential=Get-TestVmCredentialFile $credentialPath lab-admin ([guid]$plan.VmId)
  Assert-TestVmSessionSupervision $State
  # A network request that the slot cannot serve stops here, before the reservation (#436).
  if($plan.PSObject.Properties['Network']){$null=Get-TestVmRunNetwork ([guid]$plan.VmId)}
  Set-TestVmSessionPhase $State Reserve $plan.OperationTimeoutSeconds
  $grant=New-TestVmReservation ([guid]$plan.VmId) ([guid]$plan.BaselineCheckpointId) $plan.OwnerRepo $plan.Issue $plan.SessionId $plan.RunId ([datetime]::Parse($plan.ExpiresUtc))
  $terminal.GrantGeneration=$grant.Generation
  Write-TestVmSessionJson (Join-Path $plan.ArtifactsPath 'grant-custody.json') $grant
  $preflightPath=Join-Path $plan.ArtifactsPath 'preflight';New-TestVmSessionDirectory $preflightPath
  $context=Get-TestVmSessionContext $plan $credential $preflightPath
  Set-TestVmSessionPhase $State Eligibility $plan.PreflightTimeoutSeconds
  Assert-TestVmSessionScript $plan.PreflightPath $plan.PreflightHash Context
  $eligibility=Read-TestVmSessionRoleResult (Invoke-TestVmSessionRole $plan.PreflightPath $context $plan.PreflightTimeoutSeconds) $context
  Assert-TestVmSessionSupervision $State
  if(-not $eligibility.Eligible){
   Set-TestVmSessionPhase $State Return $plan.ReturnTimeoutSeconds;$returnAttempted=$true
   Invoke-TestVmSessionUnstartedReturn $State $grant $context $eligibility;$returned=$true;$terminal.CanonicalOutcome='PolicyRefusalReturned';$terminal.PolicyReason=$eligibility.ReasonCode
  }else{
   Set-TestVmSessionPhase $State Checkpoint $plan.OperationTimeoutSeconds
   New-TestVmSessionCheckpoint $plan $grant
   Assert-TestVmSessionSupervision $State
   $scenarioPath=Join-Path $plan.ArtifactsPath 'scenario';$context=Get-TestVmSessionContext $plan $credential $scenarioPath
   Set-TestVmSessionPhase $State Scenario $plan.ScenarioPhaseTimeoutSeconds;$scenarioStarted=$true
   $parameters=@{ScenarioPath=$plan.ScenarioPath;PayloadPath=$plan.PayloadPath;CheckpointName=$plan.BaselineCheckpointName;VmName=$plan.VmName;NamePrefix=$plan.NamePrefix;VmId=[guid]$plan.VmId;ResetPolicy='Never';KeepOnFailure=$true;Credential=$credential;ArtifactsPath=$scenarioPath;BuildId=$plan.BuildId;BootTimeoutSeconds=$plan.BootTimeoutSeconds;ScenarioTimeoutSeconds=$plan.ScenarioTimeoutSeconds;OperationTimeoutSeconds=$plan.OperationTimeoutSeconds;GuestOnly=$true;ReservationPath=$grant.ReservationPath;Token=$grant.Token;Generation=$grant.Generation;VerifyBaseline=(Invoke-TestVmSessionVerifier $plan)}
   if($plan.PSObject.Properties['ContinuationScenarioPath']){$parameters.ContinuationScenarioPath=$plan.ContinuationScenarioPath}
   if($plan.PSObject.Properties['Network']){$parameters.NetworkRequest=$plan.Network.request}
   Assert-TestVmSessionScript $plan.ScenarioPath $plan.ScenarioHash Scenario
   $run=Invoke-TestVmRun @parameters
   $terminal.FirstScenarioExitCode=$run.TestExitCode
   $context.GuestRoot=$run.GuestRoot;$context.TestExitCode=$run.TestExitCode;$context.ReservationPath=$grant.ReservationPath;$context.Token=$grant.Token;$context.Generation=$grant.Generation
   if($run.Export -eq 'Succeeded' -and $run.Diagnostics -eq 'Succeeded' -and $plan.PSObject.Properties['ContinuationProbePath'] -and $run.FailureStage -ne 'Network'){$terminal.ContinuationCount=Invoke-TestVmSessionContinuation $State $grant $context}
   Assert-TestVmSessionSupervision $State
   Set-TestVmSessionPhase $State Return $plan.ReturnTimeoutSeconds;$returnAttempted=$true
   Invoke-TestVmSessionOwnedReturn $State $grant $context;$returned=$true
   $terminal.CanonicalOutcome=if($context.ContainsKey('ProductLifecycleDisposition')){if($context.ProductLifecycleDisposition -eq 'Continue'){'ProductCompletedReturned'}elseif($context.ContinuationExitCode -eq 0){'CompletedAfterContinuation'}else{'ScenarioFailedReturned'}}elseif($run.ExitCode -eq 0){'Completed'}else{'ScenarioFailedReturned'}
  }
 }catch{
  $terminal.OriginalError=@{Phase=$State.Phase;ExceptionClass=$_.Exception.GetType().Name;Code=($State.Phase+'BoundaryFailure')}
  if(-not $grant){$terminal.CanonicalOutcome='AdmissionFailed'}
  $terminal.CanonicalOutcome=if($grant){'UncertainOwnership'}else{'AdmissionFailed'}
  if($grant -and -not $scenarioStarted -and -not $returnAttempted -and (Test-TestVmSessionSupervision $State)){
   try{
    $errorPath=Join-Path $plan.ArtifactsPath 'preflight-error.json';Write-TestVmSessionJson $errorPath $terminal.OriginalError
    if(-not $context){$context=Get-TestVmSessionContext $plan $credential $plan.ArtifactsPath}
    $failure=[pscustomobject]@{Disposition='PreflightError';ReasonCode='PreflightRoleError';EvidencePath=$errorPath;EvidenceHash=(Get-FileHash -LiteralPath $errorPath).Hash}
    Set-TestVmSessionPhase $State Return $plan.ReturnTimeoutSeconds;$returnAttempted=$true
    Invoke-TestVmSessionUnstartedReturn $State $grant $context $failure;$returned=$true;$terminal.CanonicalOutcome='PreflightErrorReturned'
   }catch{$terminal.CanonicalOutcome='ReturnFailed'}
  }
  if($grant -and $scenarioStarted -and -not $returnAttempted -and (Test-TestVmSessionSupervision $State)){
   try{Set-TestVmSessionPhase $State Return $plan.ReturnTimeoutSeconds;$returnAttempted=$true;Invoke-TestVmSessionOwnedReturn $State $grant $context;$returned=$true;$terminal.CanonicalOutcome='FailureReturned'}catch{$terminal.CanonicalOutcome='ReturnFailed'}
  }
 }finally{
  $terminal.CanonicalReturnSucceeded=$returned
  if($grant){
   Set-TestVmSessionPhase $State VerifyTerminal (2*$plan.OperationTimeoutSeconds+1)
   $terminal.Predicates=@(Get-TestVmSessionPredicates $plan $grant);$terminal.FirstFailures=@($terminal.Predicates|Where-Object {-not $_.Pass})
   if($terminal.FirstFailures.Count){Start-Sleep -Milliseconds 100;$terminal.Predicates=@(Get-TestVmSessionPredicates $plan $grant)}
   $terminal.VerificationDisposition=if(@($terminal.Predicates|Where-Object {-not $_.Pass}).Count){'VerificationDiscrepancy'}elseif($terminal.FirstFailures.Count){'Reconciled'}else{'Verified'}
  }
  Write-TestVmSessionJson (Join-Path $plan.ArtifactsPath 'canonical-terminal.json') $terminal
  Set-TestVmSessionPhase $State Finished 10
 }
 [pscustomobject]$terminal
}
