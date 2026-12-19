function Invoke-TestVmSessionContinuation($State,$Grant,[hashtable]$Context) {
 $plan=$State.Plan
 New-TestVmFirstExport $plan $Grant $Context
 $Context.Stage='AfterFirstExport'
 $originalArtifacts=$Context.ArtifactsPath;$count=0;$probeCount=0
 try{
  while($true){
   Assert-TestVmSessionSupervision $State
   if($Context.Stage -eq 'AwaitUserRestart' -and [datetime]::UtcNow -ge [datetime]::Parse($plan.RestartDeadlineUtc).ToUniversalTime()){throw 'Authorized user restart deadline expired.'}
   Assert-TestVmFirstExport $plan $Grant $Context
   $lease=Get-TestVmReservation ([guid]$plan.VmId)
   $journal=Get-Content -LiteralPath (Join-Path (Get-TestVmStateRoot) "$($plan.VmId).json") -Raw|ConvertFrom-Json
   if($lease.state -ne 'Reserved' -or $lease.generation -ne $Grant.Generation -or $journal.State -ne 'Dirty' -or $journal.RunId -cne (Split-Path $Context.GuestRoot -Leaf)){throw 'Continuation original dirty grant changed.'}
   $probeCount++;$path=Join-Path $plan.ArtifactsPath ('continuation-probe-'+$probeCount);New-TestVmSessionDirectory $path
   $Context.ArtifactsPath=$path;$Context.InternalPhaseDeadlineUtc=if($Context.Stage -eq 'AwaitUserRestart'){$plan.RestartDeadlineUtc}else{$plan.DeadlineUtc}
   Assert-TestVmSessionScript $plan.ContinuationProbePath $plan.ContinuationProbeHash Context
   $result=Read-TestVmSessionRoleResult (Invoke-TestVmSessionRole $plan.ContinuationProbePath $Context $plan.PreflightTimeoutSeconds) $Context -Continuation
   if($Context.Stage -eq 'AfterFirstExport' -and $result.Disposition -eq 'Continue'){$Context.ProductLifecycleDisposition='Continue';return 0}
   if($result.Disposition -eq 'Refuse'){throw 'Product continuation refused; checked return required.'}
   if($Context.Stage -eq 'AwaitUserRestart' -and $result.Disposition -eq 'Continue'){
    $Context.ArtifactsPath=$originalArtifacts;$Context.ExecutionEntry='Continuation'
    $Context.ContinuationScenarioHash=$plan.ContinuationScenarioHash
    # Public entry takes the same original grant. Never Stage or Invoke again.
    $code=@(Invoke-TestVmOperation Execute $Context $plan.ScenarioTimeoutSeconds)
    if($code.Count -ne 1){throw 'Continuation exit protocol ambiguous.'}
    $Context.ContinuationExitCode=$code[0]
    Invoke-TestVmOperation Export $Context $plan.OperationTimeoutSeconds|Out-Null
    $Context.ProductLifecycleDisposition='Continued';$count++;return $count
   }
   if($result.Disposition -ne 'RestartRequired'){throw 'Unknown continuation transition.'}
   $remaining=([datetime]::Parse($plan.RestartDeadlineUtc).ToUniversalTime()-[datetime]::UtcNow).TotalSeconds
   if($remaining -le 0){throw 'Authorized user restart deadline expired.'}
   if($Context.Stage -ne 'AwaitUserRestart'){
    $Context.Stage='AwaitUserRestart'
    Set-TestVmSessionPhase $State Continuation ([int][math]::Ceiling($remaining))
   }
   # No automatic restart, user login, approval or prompt loop.
   Start-Sleep -Milliseconds ([int][math]::Min(1000,$remaining*1000))
  }
 }finally{$Context.ArtifactsPath=$originalArtifacts}
}
