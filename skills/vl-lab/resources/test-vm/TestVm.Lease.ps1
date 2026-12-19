# Lease transitions execute inside the existing VM mutex; no child reacquires it.
Set-StrictMode -Version Latest
function Get-TestVmLeasePath([guid]$VmId) { Join-Path (Get-TestVmStateRoot) "$VmId.lease.json" }
function Read-TestVmLease([string]$Path) {
    $v=Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json
    if ($v.version -ne 1 -or $v.host_id -cne $env:COMPUTERNAME -or $v.state -notin @('Reserved','Returning','Blocked','Available')) { throw 'Invalid lease; reconcile.' }
    $v
}
function Write-TestVmLease([string]$Path,$Value) {
    $directory=Split-Path $Path
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    if ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unsafe state directory.' }
    $acl=[Security.AccessControl.DirectorySecurity]::new(); $acl.SetAccessRuleProtection($true,$false)
    foreach($sid in @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value,'S-1-5-18','S-1-5-32-544')) {
        $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),'FullControl','ContainerInherit,ObjectInherit','None','Allow'))
    }
    [IO.Directory]::SetAccessControl($directory,$acl)
    $record=[ordered]@{}
    if($Value -is [System.Collections.IDictionary]){foreach($key in $Value.Keys){$record[$key]=$Value[$key]}}
    else{foreach($property in $Value.PSObject.Properties){$record[$property.Name]=$property.Value}}
    Write-TestVmJournal $Path $record
    $back=Read-TestVmLease $Path
    if($back.generation -ne $Value.generation -or $back.state -ne $Value.state){throw 'Lease readback failed.'}
}
function Assert-TestVmGrant([guid]$VmId,[string]$ReservationPath,[string]$Token,[long]$Generation,[guid]$BaselineCheckpointId,[switch]$ReturnOperation) {
    if([IO.Path]::GetFullPath($ReservationPath) -ine [IO.Path]::GetFullPath((Get-TestVmLeasePath $VmId))){throw 'Reservation path mismatch.'}
    $v=Read-TestVmLease $ReservationPath
    if($v.vm_id -ne [string]$VmId -or -not $Token -or $v.token -cne $Token -or $v.generation -ne $Generation -or $v.baseline_checkpoint_id -ne [string]$BaselineCheckpointId -or $v.state -notin @('Reserved','Returning') -or [datetime]::Parse($v.expires_utc).ToUniversalTime() -le [datetime]::UtcNow){throw 'Grant invalid, expired or blocked.'}
    if($v.PSObject.Properties['grant_scope'] -and $v.grant_scope -eq 'ReturnOnly' -and -not $ReturnOperation){throw 'Return-only grant cannot execute scenarios or checkpoints.'}
    $v
}
function New-TestVmReservation {
    param([guid]$VmId,[guid]$BaselineCheckpointId,[string]$OwnerRepo,[string]$Issue,[string]$Session,[string]$Run,[datetime]$ExpiresUtc)
    if($VmId -eq [guid]::Empty -or $BaselineCheckpointId -eq [guid]::Empty -or -not $OwnerRepo -or -not $Issue -or -not $Session -or -not $Run -or $ExpiresUtc.ToUniversalTime() -le [datetime]::UtcNow){throw 'Exact identities and future expiry required.'}
    $m=Enter-TestVmLock $VmId
    try {
        $path=Get-TestVmLeasePath $VmId; $generation=1
        if(Test-Path -LiteralPath $path){$old=Read-TestVmLease $path;if($old.state -ne 'Available'){throw 'Existing ownership requires reconciliation.'};$generation=[long]$old.generation+1}
        $journal=Join-Path (Get-TestVmStateRoot) "$VmId.json"
        if(Test-Path -LiteralPath $journal){$dirty=Get-Content -LiteralPath $journal -Raw|ConvertFrom-Json;if($dirty.State -ne 'Clean'){throw 'Dirty journal requires reconciliation.'}}
        $v=[ordered]@{version=1;host_id=$env:COMPUTERNAME;vm_id=[string]$VmId;owner_repo=$OwnerRepo;issue=$Issue;session=$Session;run=$Run;token=[guid]::NewGuid().ToString('N');generation=$generation;expires_utc=$ExpiresUtc.ToUniversalTime().ToString('o');baseline_checkpoint_id=[string]$BaselineCheckpointId;state='Reserved';evidence_paths=@()}
        Write-TestVmLease $path $v
        [pscustomobject]@{ReservationPath=$path;Token=$v.token;Generation=$generation}
    } finally {$m.ReleaseMutex();$m.Dispose()}
}
function Get-TestVmReservation([guid]$VmId) {
    $m=Enter-TestVmLock $VmId
    try {Read-TestVmLease (Get-TestVmLeasePath $VmId) | Select-Object version,host_id,vm_id,owner_repo,issue,session,run,generation,expires_utc,baseline_checkpoint_id,state,evidence_paths} finally {$m.ReleaseMutex();$m.Dispose()}
}
function Reconcile-TestVmReservation([guid]$VmId) {
    # Read-only evidence. Expiry or missing process never releases ownership.
    Get-TestVmReservation $VmId
}
function Complete-TestVmReservation {
 param([guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,[hashtable]$Context,[scriptblock]$VerifyBaseline,[int]$TimeoutSeconds=300)
 if(-not $VerifyBaseline -or $Context.VmId -ne $VmId -or $Context.CheckpointId -ne $BaselineCheckpointId -or -not $Context.ArtifactsPath){throw 'Exact return context and independent approved verifier required.'}
 $m=Enter-TestVmLock $VmId
 try {
  $v=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId
  Invoke-TestVmCheckedReturnLocked $v $VmId $BaselineCheckpointId $ReservationPath $Token $Generation $Context $VerifyBaseline $TimeoutSeconds
 } finally {$m.ReleaseMutex();$m.Dispose()}
}

# Internal: caller already owns the VM mutex and has validated the grant.
function Invoke-TestVmCheckedReturnLocked($v,[guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,[hashtable]$Context,[scriptblock]$VerifyBaseline,[int]$TimeoutSeconds,$ValidatedPreStagingEvidence=$null,$ValidatedExistingGuestReturn=$null,$ValidatedRetainedExport=$null) {
  $Context.ReservationPath=$ReservationPath;$Context.Token=$Token;$Context.Generation=$Generation;$Context.ReturnOnly=$true
  if($ValidatedPreStagingEvidence){Assert-TestVmHostExportPaths $Context.ArtifactsPath}
  $v.state='Returning';Write-TestVmLease $ReservationPath $v
  $returnStage='Return.Export'
  try {
   if($ValidatedExistingGuestReturn){
    $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
    Invoke-TestVmOperationLocked Ready $Context $TimeoutSeconds | Out-Null
   }
   foreach($action in @('Export','Restore','Ready')) {
    $returnStage='Return.'+$action
    $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
    if($action -eq 'Export' -and $ValidatedRetainedExport){$null=Confirm-TestVmRetainedExport $ValidatedRetainedExport}
    elseif($action -eq 'Export' -and $ValidatedPreStagingEvidence){Export-TestVmPreStagingEvidence $ValidatedPreStagingEvidence $Context}
    else{Invoke-TestVmOperationLocked $action $Context $TimeoutSeconds | Out-Null}
   }
   $returnStage='Return.Verify'
   Invoke-TestVmBaselineVerification $VerifyBaseline $Context $TimeoutSeconds
   $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
   $returnStage='Return.Publish'
   Write-TestVmJournal (Join-Path (Get-TestVmStateRoot) "$VmId.json") @{State='Clean';CheckpointId=[string]$BaselineCheckpointId;Artifacts=$Context.ArtifactsPath}
   $v.state='Available';$v.token='';$v.evidence_paths=@($Context.ArtifactsPath);Write-TestVmLease $ReservationPath $v
  } catch {$diagnostic=Get-TestVmReturnError $_.Exception $returnStage;$v.state='Blocked';$v|Add-Member -NotePropertyName last_return_failure -NotePropertyValue $diagnostic -Force;Write-TestVmLease $ReservationPath $v;$failure=[InvalidOperationException]::new('Return failed; ownership remains blocked.');$failure.Data['TestVmReturnError']=$diagnostic;throw $failure}
}

function Invoke-TestVmBaselineVerification([scriptblock]$Verifier,[hashtable]$Context,[int]$TimeoutSeconds) {
 $verificationContext=$Context.Clone();$verificationContext.Remove('Token')
 $job=Start-Job -ArgumentList $Verifier.ToString(),$verificationContext -ScriptBlock {param($source,$context) & ([scriptblock]::Create($source)) $context}
 try {
  if(-not (Wait-Job $job -Timeout $TimeoutSeconds)){throw 'Baseline verification timeout.'}
  if($job.State -ne 'Completed'){throw 'Baseline verification failed.'}
  $checked=@(Receive-Job $job -ErrorAction Stop)
  if($checked.Count -ne 1 -or $checked[0] -isnot [bool] -or -not $checked[0]){throw 'Baseline verification not accepted.'}
 } finally {Remove-Job $job -Force -ErrorAction Stop}
}

function Get-TestVmReturnError($Exception,[string]$DefaultStage='Return.Boundary') {
 $current=$Exception;$stage=$DefaultStage
 while($current){
  if($current.Data.Contains('TestVmReturnError')){return $current.Data['TestVmReturnError']}
  if($current.Data.Contains('TestVmReturnStage')){$stage=[string]$current.Data['TestVmReturnStage'];break}
  $current=$current.InnerException
 }
 $class=$Exception.GetType().Name
 if($class -notin @('RuntimeException','MethodInvocationException','ParameterBindingException','InvalidOperationException','IOException','UnauthorizedAccessException')){$class='Other'}
 if($stage -notmatch '^(Export|Return)\.[A-Za-z]+$'){$stage='Return.Boundary'}
 @{Stage=$stage;ExceptionClass=$class;ErrorId=($stage+'.Failed');ObservedUtc=[datetime]::UtcNow.ToString('o')}
}
