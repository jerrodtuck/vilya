# Lease transitions execute inside the existing VM mutex; no child reacquires it.
Set-StrictMode -Version Latest
function Get-TestVmLeasePath([guid]$VmId) { Join-Path (Get-TestVmStateRoot) "$VmId.lease.json" }
function Read-TestVmLease([string]$Path) {
    $v=Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json
    if ($v.version -ne 1 -or $v.host_id -cne $env:COMPUTERNAME -or $v.state -notin @('Reserved','Returning','Blocked','Available')) { throw 'Invalid lease; reconcile.' }
    $v
}
# The rights on the shared state folder (#441, docs/DECISIONS.md). Hyper-V Administrators reads and changes; only
# the creating account, SYSTEM and Administrators have full control. Its files inherit these rights.
$script:TestVmHyperVAdministrators='S-1-5-32-578'
function Test-TestVmStateAccess($Acl) {
    if(-not $Acl.AreAccessRulesProtected){return $false}
    $found=@{};$accounts=0
    foreach($rule in $Acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){
        if($rule.AccessControlType -ne 'Allow' -or $rule.InheritanceFlags -ne 'ContainerInherit,ObjectInherit' -or $rule.PropagationFlags -ne 'None'){return $false}
        $sid=$rule.IdentityReference.Value
        $rights=if($sid -eq $script:TestVmHyperVAdministrators){'Modify,Synchronize'}else{'FullControl'}
        if($rule.FileSystemRights -ne [Security.AccessControl.FileSystemRights]$rights){return $false}
        # One account entry: the account that created the folder, which is not always the caller.
        if($sid -match '^S-1-(5-21|12-1)-'){$accounts++}
        elseif($sid -notin @('S-1-5-18','S-1-5-32-544',$script:TestVmHyperVAdministrators)){return $false}
        $found[$sid]=$true
    }
    $accounts -le 1 -and $found.ContainsKey('S-1-5-18') -and $found.ContainsKey('S-1-5-32-544') -and $found.ContainsKey($script:TestVmHyperVAdministrators)
}
# Sets the list only when it differs. An account without the right to set it stops here, before the write.
function Set-TestVmStateAccess([string]$Directory) {
    try {
        if(Test-TestVmStateAccess ([IO.Directory]::GetAccessControl($Directory))){return}
        $acl=[Security.AccessControl.DirectorySecurity]::new(); $acl.SetAccessRuleProtection($true,$false)
        $full=@([Security.Principal.WindowsIdentity]::GetCurrent().User.Value,'S-1-5-18','S-1-5-32-544')
        foreach($sid in $full+$script:TestVmHyperVAdministrators) {
            $rights=if($sid -eq $script:TestVmHyperVAdministrators){'Modify'}else{'FullControl'}
            $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),$rights,'ContainerInherit,ObjectInherit','None','Allow'))
        }
        [IO.Directory]::SetAccessControl($Directory,$acl)
    } catch [UnauthorizedAccessException] {
        throw "TestVm: the access list of the state folder '$Directory' is not the expected list, and this account cannot set it. Nothing was written. Repair: run one lease write (one reserve and one return) with this engine version, as the account that created the folder or as an elevated administrator."
    }
}
function Write-TestVmLease([string]$Path,$Value) {
    $directory=Split-Path $Path
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    if ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unsafe state directory.' }
    Set-TestVmStateAccess $directory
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
        $path=Get-TestVmLeasePath $VmId; $generation=1; $old=$null
        if(Test-Path -LiteralPath $path){$old=Read-TestVmLease $path;if($old.state -ne 'Available'){throw 'Existing ownership requires reconciliation.'};$generation=[long]$old.generation+1}
        $journal=Join-Path (Get-TestVmStateRoot) "$VmId.json"
        if(Test-Path -LiteralPath $journal){$dirty=Get-Content -LiteralPath $journal -Raw|ConvertFrom-Json;if($dirty.State -ne 'Clean'){throw 'Dirty journal requires reconciliation.'}}
        # Below the reserve minimum, Reserve writes no lease (#424).
        $freeSpace=Assert-TestVmFreeSpace $VmId Reserve
        $v=[ordered]@{version=1;host_id=$env:COMPUTERNAME;vm_id=[string]$VmId;owner_repo=$OwnerRepo;issue=$Issue;session=$Session;run=$Run;token=[guid]::NewGuid().ToString('N');generation=$generation;expires_utc=$ExpiresUtc.ToUniversalTime().ToString('o');baseline_checkpoint_id=[string]$BaselineCheckpointId;state='Reserved';evidence_paths=@();free_space_at_reserve=(ConvertTo-TestVmFreeSpaceRecord $freeSpace);lab_settings_at_reserve=(Get-TestVmLabSettingsEvidence)}
        # A worker with an older grant can still see that an operator reset ended it (#429, condition 3).
        if($old -and $old.PSObject.Properties['last_operator_reset']){$v.last_operator_reset=$old.last_operator_reset}
        Write-TestVmLease $path $v
        [pscustomobject]@{ReservationPath=$path;Token=$v.token;Generation=$generation;FreeSpace=$freeSpace}
    } finally {$m.ReleaseMutex();$m.Dispose()}
}
function Get-TestVmReservation([guid]$VmId) {
    $m=Enter-TestVmLock $VmId
    try {Read-TestVmLease (Get-TestVmLeasePath $VmId) | Select-Object version,host_id,vm_id,owner_repo,issue,session,run,generation,expires_utc,baseline_checkpoint_id,state,evidence_paths,last_operator_reset} finally {$m.ReleaseMutex();$m.Dispose()}
}
function Reconcile-TestVmReservation([guid]$VmId) {
    # Read-only evidence. Expiry or missing process never releases ownership.
    Get-TestVmReservation $VmId
}
function Complete-TestVmReservation {
 param([guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,[hashtable]$Context,[scriptblock]$VerifyBaseline,[int]$TimeoutSeconds=300)
 if(-not $VerifyBaseline -or $Context.VmId -ne $VmId -or $Context.CheckpointId -ne $BaselineCheckpointId -or -not $Context.ArtifactsPath){throw 'Exact return context and independent approved verifier required.'}
 # Refuse before the lock: the lease keeps its state and the caller can return again with a short path (#427).
 Assert-TestVmArtifactsPath $Context.ArtifactsPath Context
 $m=Enter-TestVmLock $VmId
 try {
  $v=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId
  Invoke-TestVmCheckedReturnLocked $v $VmId $BaselineCheckpointId $ReservationPath $Token $Generation $Context $VerifyBaseline $TimeoutSeconds
 } finally {$m.ReleaseMutex();$m.Dispose()}
}

# Internal: caller already owns the VM mutex and has validated the grant.
# A caller that writes the lease before this call passes the gate result it measured first, in CheckedFreeSpace.
function Invoke-TestVmCheckedReturnLocked($v,[guid]$VmId,[guid]$BaselineCheckpointId,[string]$ReservationPath,[string]$Token,[long]$Generation,[hashtable]$Context,[scriptblock]$VerifyBaseline,[int]$TimeoutSeconds,$ValidatedPreStagingEvidence=$null,$ValidatedExistingGuestReturn=$null,$ValidatedRetainedExport=$null,$CheckedFreeSpace=$null) {
  # Below the return minimum, the return refuses before it writes Returning (#424). The lease keeps its state.
  $freeSpace=if($CheckedFreeSpace){$CheckedFreeSpace}else{Assert-TestVmFreeSpace $VmId Return}
  $Context.ReservationPath=$ReservationPath;$Context.Token=$Token;$Context.Generation=$Generation;$Context.ReturnOnly=$true
  $v|Add-Member -NotePropertyName free_space_at_return -NotePropertyValue (ConvertTo-TestVmFreeSpaceRecord $freeSpace) -Force
  # A return does not compare the settings file: its VM and baseline are the lease's (#500). The evidence says which file it used.
  $labSettings=Get-TestVmLabSettingsEvidence
  $v|Add-Member -NotePropertyName lab_settings_at_return -NotePropertyValue $labSettings -Force
  Write-TestVmLabSettingsEvidence $labSettings $Context.ArtifactsPath $(if($ValidatedRetainedExport){$ValidatedRetainedExport.Root})
  $v.state='Returning';Write-TestVmLease $ReservationPath $v
  try {
   # A slot is not connected outside a run (#436): before any guest work, and again after Restore.
   $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
   Disconnect-TestVmNetwork $Context $TimeoutSeconds
   if($ValidatedExistingGuestReturn){
    $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
    Invoke-TestVmOperationLocked Ready $Context $TimeoutSeconds | Out-Null
   }
   foreach($action in @('Export','Restore','Ready')) {
    $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
    if($action -eq 'Export' -and $ValidatedRetainedExport){$null=Confirm-TestVmRetainedExport $ValidatedRetainedExport}
    elseif($action -eq 'Export' -and $ValidatedPreStagingEvidence){Export-TestVmPreStagingEvidence $ValidatedPreStagingEvidence $Context}
    else{Invoke-TestVmOperationLocked $action $Context $TimeoutSeconds | Out-Null}
    if($action -eq 'Restore'){Disconnect-TestVmNetwork $Context $TimeoutSeconds}
   }
   Invoke-TestVmBaselineVerification $VerifyBaseline $Context $TimeoutSeconds
   # Only after the baseline is proven: remove this run's recorded checkpoints, then verify the chain again (#424).
   if(@(Get-TestVmRunCheckpointRecord $v).Count){
    $null=Invoke-TestVmRunCheckpointRemovalLocked $v $VmId $BaselineCheckpointId $ReservationPath $Token $Generation $Context $TimeoutSeconds
    Invoke-TestVmBaselineVerification $VerifyBaseline $Context $TimeoutSeconds
   }
   $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId -ReturnOperation
   Write-TestVmJournal (Join-Path (Get-TestVmStateRoot) "$VmId.json") @{State='Clean';CheckpointId=[string]$BaselineCheckpointId;Artifacts=$Context.ArtifactsPath}
   $v.state='Available';$v.token='';$v.evidence_paths=@($Context.ArtifactsPath);Write-TestVmLease $ReservationPath $v
  } catch {$v.state='Blocked';Write-TestVmLease $ReservationPath $v;throw 'Return failed; ownership remains blocked.'}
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
