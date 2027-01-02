# Operator reset of one shared lab slot (#429). Only Reset-LabSlot.ps1 calls this file.
# The operator runs the entry at an interactive elevated Windows PowerShell console. A session plan, a scenario or a
# worker script never calls it, and the host checks below refuse that call.
# The reset restores the recorded baseline, removes the checkpoints below it, starts the VM, runs the standard verifier
# and releases the lease Available only when each step passes. Otherwise the lease stays Blocked with no grant.
# No lease token, password or credential data goes into the output or the log.
Set-StrictMode -Version Latest

# Condition 1 (#429): the elevation, the interactive host and the caller. Tests replace this function.
function Get-TestVmSlotResetHostFacts {
 $principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
 $nonInteractive=@()
 if(-not [Environment]::UserInteractive){$nonInteractive+='the Windows session is not interactive'}
 if($Host.Name -cne 'ConsoleHost'){$nonInteractive+="the PowerShell host is '$($Host.Name)', not the console"}
 # Session processes start with -NonInteractive (Invoke-TestVmSession.ps1, TestVm.SessionSupervisor.ps1). PowerShell accepts the abbreviation -noni.
 if(@([Environment]::GetCommandLineArgs()|Select-Object -Skip 1|Where-Object {$_ -match '^[-/]noni'}).Count){$nonInteractive+='PowerShell started with -NonInteractive'}
 try{if([Console]::IsInputRedirected){$nonInteractive+='standard input is redirected'}}catch{$nonInteractive+='standard input cannot be checked'}
 # Each script frame other than the entry and this file is a calling script.
 $allowed=@((Join-Path $PSScriptRoot 'Reset-LabSlot.ps1'),(Join-Path $PSScriptRoot 'TestVm.SlotReset.ps1'))
 $callers=@(Get-PSCallStack|Where-Object {$_.ScriptName}|ForEach-Object {[IO.Path]::GetFullPath($_.ScriptName)}|Where-Object {$allowed -notcontains $_}|Select-Object -Unique)
 [pscustomobject]@{Elevated=$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator);NonInteractive=$nonInteractive;CallerScripts=$callers}
}

function Assert-TestVmSlotResetHost {
 $facts=Get-TestVmSlotResetHostFacts
 $failed=@()
 if(-not $facts.Elevated){$failed+='the process is not elevated'}
 foreach($reason in @($facts.NonInteractive|Where-Object {$_})){$failed+="the host is non-interactive ($reason)"}
 $callers=@($facts.CallerScripts|Where-Object {$_})
 if($callers.Count){$failed+=('it was called by a script ('+(@($callers|ForEach-Object {Split-Path -Leaf $_}) -join ', ')+')')}
 if($failed.Count){throw ('Reset refused: '+($failed -join '; ')+'. Only the operator runs this command, directly at an interactive elevated Windows PowerShell console.')}
}

# Unlike Enter-TestVmLock, an abandoned lock is accepted: a crashed holder must not make the slot impossible to reset.
function Enter-TestVmSlotResetLock([guid]$VmId) {
 $mutex=[Threading.Mutex]::new($false,"Global\NaryaTestVm-$VmId");$abandoned=$false
 try {
  try {$owned=$mutex.WaitOne(0)} catch [Threading.AbandonedMutexException] {$owned=$true;$abandoned=$true}
  if(-not $owned){throw 'Reset refused: a live process holds the VM lock. Wait until it ends; -Force does not override a live holder.'}
 } catch {$mutex.Dispose();throw}
 [pscustomobject]@{Mutex=$mutex;Abandoned=$abandoned}
}

# A job result is a Hashtable on the live host and in the tests. Read a value from either shape.
function Get-TestVmSlotResetValue($Item,[string]$Name) {
 if($null -eq $Item){return $null}
 if($Item -is [System.Collections.IDictionary]){return $Item[$Name]}
 if($Item.PSObject.Properties[$Name]){return $Item.$Name}
 $null
}

function Get-TestVmSlotResetLeaseSummary($Lease) {
 $summary=[ordered]@{}
 foreach($name in @('state','generation','owner_repo','issue','session','run','expires_utc')){$summary[$name]=Get-TestVmSlotResetValue $Lease $name}
 $summary
}

function Get-TestVmSlotResetJournal([guid]$VmId) {
 $path=Join-Path (Get-TestVmStateRoot) "$VmId.json"
 if(-not (Test-Path -LiteralPath $path)){return [ordered]@{state='Absent';run=$null}}
 try {$journal=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json;[ordered]@{state=[string]$journal.State;run=[string](Get-TestVmSlotResetValue $journal 'RunId')}}
 catch {[ordered]@{state='Unreadable';run=$null}}
}

# Read-only: the VM with the recorded ID and its checkpoint tree, through the transport.
function Get-TestVmSlotResetVm($Slot,[int]$TimeoutSeconds) {
 try {$listed=@(Invoke-TestVmOperationLocked ListCheckpoints @{VmId=$Slot.VmId;VmName=$Slot.VmName} $TimeoutSeconds)}
 catch {throw "Reset refused: the VM $($Slot.VmId) of slot $($Slot.Slot) cannot be read ($(Get-TestVmFailureCode $_.Exception))."}
 if($listed.Count -ne 1 -or $null -eq $listed[0]){throw "Reset refused: the VM $($Slot.VmId) of slot $($Slot.Slot) cannot be read (InvalidResult)."}
 $checkpoints=@(@(Get-TestVmSlotResetValue $listed[0] 'Checkpoints')|Where-Object {$null -ne $_}|ForEach-Object {
  [pscustomobject]@{Id=[string](Get-TestVmSlotResetValue $_ 'Id');Name=[string](Get-TestVmSlotResetValue $_ 'Name');ParentId=[string](Get-TestVmSlotResetValue $_ 'ParentSnapshotId');Disks=@(@(Get-TestVmSlotResetValue $_ 'Disks')|Where-Object {$_}|ForEach-Object {[string]$_})}
 })
 [pscustomobject]@{Id=[string](Get-TestVmSlotResetValue $listed[0] 'Id');Name=[string](Get-TestVmSlotResetValue $listed[0] 'Name');State=[string](Get-TestVmSlotResetValue $listed[0] 'State');ParentId=[string](Get-TestVmSlotResetValue $listed[0] 'ParentSnapshotId');Checkpoints=$checkpoints}
}

# The checkpoints below a parent, each parent before its children. The reverse order removes a child before its parent.
function Get-TestVmSlotResetBelow($Checkpoints,[string]$ParentId,[int]$Depth=0) {
 if($Depth -gt 64){throw 'Reset refused: the checkpoint tree is deeper than 64 levels.'}
 foreach($child in @($Checkpoints|Where-Object {$_.ParentId -and $_.ParentId -eq $ParentId})){$child;Get-TestVmSlotResetBelow $Checkpoints $child.Id ($Depth+1)}
}

function Get-TestVmSlotResetCheckpointName($Checkpoints,[string]$Id) {
 if(-not $Id){return '(none)'}
 $hit=@($Checkpoints|Where-Object {$_.Id -eq $Id})
 if($hit.Count){$hit[0].Name}else{$Id}
}

# Each check before the first change. A refusal changes nothing. The caller holds the VM lock.
function Get-TestVmSlotResetPlan($Slot,[switch]$Force,[int]$TimeoutSeconds) {
 $leasePath=Get-TestVmLeasePath $Slot.VmId;$status='Absent';$old=$null;$generation=[long]1
 if(Test-Path -LiteralPath $leasePath){
  try {$old=Read-TestVmLease $leasePath;if([string]$old.vm_id -ne [string]$Slot.VmId){throw 'Lease VM mismatch.'};$generation=[long]$old.generation+1;$status='Readable'}
  catch {$old=$null;$generation=[long]1;$status='Unreadable'}
 }
 if($status -eq 'Unreadable' -and -not $Force){throw "Reset refused: the lease file of slot $($Slot.Slot) cannot be read. Run again with -Force to replace it. The reset copies the old file, with any token removed, to its log folder."}
 if($status -eq 'Readable' -and [string]$old.state -eq 'Reserved' -and -not $Force){
  $expires=try{[datetime]::Parse([string]$old.expires_utc).ToUniversalTime()}catch{[datetime]::MaxValue}
  if($expires -gt [datetime]::UtcNow){throw "Reset refused: slot $($Slot.Slot) has an unexpired Reserved lease. Owner $($old.owner_repo), issue $($old.issue), expires $($old.expires_utc). Run again with -Force to end that cycle."}
 }
 $vm=Get-TestVmSlotResetVm $Slot $TimeoutSeconds
 if($vm.Id -ne [string]$Slot.VmId -or $vm.Name -cne $Slot.VmName){throw "Reset refused: the VM with ID $($Slot.VmId) is not named '$($Slot.VmName)'."}
 $baseline=@($vm.Checkpoints|Where-Object {$_.Id -eq [string]$Slot.BaselineCheckpointId})
 if($baseline.Count -ne 1){throw "Reset refused: the baseline checkpoint $($Slot.BaselineCheckpointId) of slot $($Slot.Slot) is absent on the VM."}
 if($baseline[0].Name -cne $Slot.BaselineCheckpointName){throw "Reset refused: the baseline checkpoint $($Slot.BaselineCheckpointId) is named '$($baseline[0].Name)', not '$($Slot.BaselineCheckpointName)'."}
 $delete=@(Get-TestVmSlotResetBelow $vm.Checkpoints $baseline[0].Id)
 $ancestors=@();$cursor=$baseline[0].ParentId
 while($cursor -and $ancestors.Count -lt 64){$hit=@($vm.Checkpoints|Where-Object {$_.Id -eq $cursor});if(-not $hit.Count){break};$ancestors+=$hit[0].Id;$cursor=$hit[0].ParentId}
 $deleteIds=@($delete|ForEach-Object {$_.Id})
 $keep=@($vm.Checkpoints|Where-Object {$deleteIds -notcontains $_.Id}|ForEach-Object {
  $role=if($_.Id -eq $baseline[0].Id){'the baseline'}elseif($ancestors -contains $_.Id){'an ancestor of the baseline'}else{'not below the baseline'}
  [pscustomobject]@{Id=$_.Id;Name=$_.Name;Role=$role}
 })
 [pscustomobject]@{Slot=$Slot;LeasePath=$leasePath;LeaseStatus=$status;OldLease=$(if($old){Get-TestVmSlotResetLeaseSummary $old}else{$null});Generation=$generation
  Journal=(Get-TestVmSlotResetJournal $Slot.VmId);Vm=$vm;VmParentName=(Get-TestVmSlotResetCheckpointName $vm.Checkpoints $vm.ParentId);Delete=$delete;Keep=$keep;Force=[bool]$Force}
}

function Write-TestVmSlotResetLine([string]$Text) {Write-Host "Reset-LabSlot: $Text"}

# Step 3 of the plan: print what the reset discards, before the first change. Ask no question.
function Write-TestVmSlotResetPlan($Plan,[bool]$Abandoned) {
 $s=$Plan.Slot
 Write-TestVmSlotResetLine "slot $($s.Slot), VM $($s.VmName) ($($s.VmId)), baseline $($s.BaselineCheckpointName)."
 Write-TestVmSlotResetLine 'The reset discards this state. It asks no question.'
 if($Plan.LeaseStatus -eq 'Readable'){$l=$Plan.OldLease;Write-TestVmSlotResetLine "  Lease: $($l.state), generation $($l.generation), owner $($l.owner_repo), issue $($l.issue), session $($l.session), run $($l.run), expires $($l.expires_utc)."}
 elseif($Plan.LeaseStatus -eq 'Unreadable'){Write-TestVmSlotResetLine '  Lease: the file cannot be read. -Force replaces it.'}
 else {Write-TestVmSlotResetLine '  Lease: absent.'}
 Write-TestVmSlotResetLine ("  Journal: $($Plan.Journal.state)"+$(if($Plan.Journal.run){", run $($Plan.Journal.run)"}else{''})+'.')
 Write-TestVmSlotResetLine "  VM: $($Plan.Vm.State), current parent $($Plan.VmParentName)."
 if($Abandoned){Write-TestVmSlotResetLine '  Lock: abandoned by a process that ended. The reset continues and records it.'}
 if($Plan.Force){Write-TestVmSlotResetLine '  Force: yes.'}
 foreach($c in @($Plan.Delete)){Write-TestVmSlotResetLine "  Delete: $($c.Name) ($($c.Id))."}
 if(-not @($Plan.Delete).Count){Write-TestVmSlotResetLine '  Delete: no checkpoint is below the baseline.'}
 foreach($c in @($Plan.Keep)){Write-TestVmSlotResetLine "  Keep: $($c.Name) ($($c.Role))."}
 Write-TestVmSlotResetLine "  New generation: $($Plan.Generation)."
}

# A copy of an unreadable lease for the log. Any token value is removed first (condition 2).
function Copy-TestVmSlotResetUnreadableLease([string]$LeasePath,[string]$LogDir) {
 $raw=[IO.File]::ReadAllText($LeasePath)
 $raw=[regex]::Replace($raw,'("token"\s*:\s*)"[^"]*"','$1"(removed)"')
 $raw=[regex]::Replace($raw,'\b[0-9A-Fa-f]{32}\b','(removed)')
 Set-Content -LiteralPath (Join-Path $LogDir 'lease-before-unreadable.txt') -Value $raw -Encoding UTF8
}

function Get-TestVmSlotResetFailedCheck([string]$LogDir) {
 $file=@(Get-ChildItem -LiteralPath $LogDir -Filter 'baseline-verification-*.json' -File -ErrorAction SilentlyContinue|Sort-Object Name|Select-Object -Last 1)
 if(-not $file.Count){return $null}
 try {[string](Get-TestVmSlotResetValue (Get-Content -LiteralPath $file[0].FullName -Raw|ConvertFrom-Json) 'FailedCheck')} catch {$null}
}

# Exception text can hold anything. Only these engine messages, which hold no secret, go to the output and the log.
function Get-TestVmSlotResetFailureDetail($Exception) {
 $message=[string]$Exception.Message
 foreach($prefix in @('Run checkpoint','Checkpoint is not recorded','Baseline verification','Grant invalid','Return-only grant','Lease readback','Invalid lease','TestVm:')){if($message.StartsWith($prefix)){return $message}}
 $Exception.GetType().Name
}

function Get-TestVmSlotResetAfter($Slot,[int]$TimeoutSeconds) {
 $after=[ordered]@{lease_state=$null;generation=$null;journal=(Get-TestVmSlotResetJournal $Slot.VmId).state;vm_state=$null;vm_parent=$null;checkpoints=@()}
 try {$lease=Read-TestVmLease (Get-TestVmLeasePath $Slot.VmId);$after.lease_state=[string]$lease.state;$after.generation=$lease.generation} catch {$after.lease_state='Unreadable'}
 try {$vm=Get-TestVmSlotResetVm $Slot $TimeoutSeconds;$after.vm_state=$vm.State;$after.vm_parent=Get-TestVmSlotResetCheckpointName $vm.Checkpoints $vm.ParentId;$after.checkpoints=@($vm.Checkpoints|ForEach-Object {[ordered]@{id=$_.Id;name=$_.Name}})}
 catch {$after.vm_state='Unreadable'}
 $after
}

# Step 4 of the plan, under the VM lock. Pass: Clean journal and Available lease with no token. Fail: Blocked lease with no token.
# vilya-size-exception: one ordered operator reset whose step names and log are one contract. #436 added
# its disconnect steps.
function Invoke-TestVmSlotResetChange($Plan,[bool]$Abandoned,[string]$LogRoot,[pscredential]$Credential,[string]$CredentialPath,[int]$OperationTimeoutSeconds,[int]$BootTimeoutSeconds) {
 $s=$Plan.Slot;$started=[datetime]::UtcNow;$resetId="$($s.Slot)-"+$started.ToString('yyyyMMddTHHmmssfffZ')
 $logDir=Join-Path $LogRoot $resetId
 if(Test-Path -LiteralPath $logDir){throw "Reset refused: the log folder $logDir exists already."}
 New-Item -ItemType Directory -Path $logDir -Force|Out-Null
 $logFile=Join-Path $logDir 'reset.json'
 if($Plan.LeaseStatus -eq 'Unreadable'){Copy-TestVmSlotResetUnreadableLease $Plan.LeasePath $logDir}
 $ended=if($Plan.OldLease){$Plan.OldLease}else{[ordered]@{state=$Plan.LeaseStatus}}
 $record=[ordered]@{schema=1;command='Reset-LabSlot';slot=$s.Slot;host_id=$s.HostId;vm_id=[string]$s.VmId;vm_name=$s.VmName;baseline_checkpoint_id=[string]$s.BaselineCheckpointId;baseline_checkpoint_name=$s.BaselineCheckpointName
  started_utc=$started.ToString('o');force=$Plan.Force;abandoned_lock=$Abandoned;generation=$Plan.Generation
  before=[ordered]@{lease_status=$Plan.LeaseStatus;lease=$Plan.OldLease;journal=$Plan.Journal;vm_state=$Plan.Vm.State;vm_parent=$Plan.VmParentName;checkpoints=@($Plan.Vm.Checkpoints|ForEach-Object {[ordered]@{id=$_.Id;name=$_.Name;parent_id=$_.ParentId}})}
  delete=@($Plan.Delete|ForEach-Object {[ordered]@{id=$_.Id;name=$_.Name}});keep=@($Plan.Keep|ForEach-Object {[ordered]@{id=$_.Id;name=$_.Name;role=$_.Role}})
  steps=@();removal=@();verifier=$null;after=$null;result='InProgress';failed_step=$null;failure=$null;failed_check=$null;finished_utc=$null}
 Write-TestVmJournal $logFile $record
 # The reset's own return-only grant. Its new generation and token end each older grant (Assert-TestVmGrant).
 $token=[guid]::NewGuid().ToString('N')
 $resetInfo=[ordered]@{utc=$record.started_utc;finished_utc=$null;result='InProgress';ended=$ended;force=$Plan.Force;abandoned_lock=$Abandoned;generation=$Plan.Generation;log_path=$logFile;failed_step=$null}
 $lease=[ordered]@{version=1;host_id=$env:COMPUTERNAME;vm_id=[string]$s.VmId;owner_repo='operator';issue='operator-reset';session='Reset-LabSlot';run=$resetId;token=$token;generation=$Plan.Generation
  expires_utc=$started.AddHours(3).ToString('o');baseline_checkpoint_id=[string]$s.BaselineCheckpointId;state='Returning';grant_scope='ReturnOnly';evidence_paths=@()
  run_checkpoints=@($Plan.Delete|ForEach-Object {[ordered]@{id=$_.Id;name=$_.Name;disks=@($_.Disks);recorded_utc=$started.ToString('o')}});last_operator_reset=$resetInfo}
 $context=@{VmId=$s.VmId;VmName=$s.VmName;CheckpointId=$s.BaselineCheckpointId;CheckpointName=$s.BaselineCheckpointName;Credential=$Credential;CredentialPath=$CredentialPath
  ReservationPath=$Plan.LeasePath;Token=$token;Generation=$Plan.Generation;ReturnOnly=$true;ArtifactsPath=$logDir;GuestRoot=(New-TestVmVerifierGuestRoot)}
 $v=$null;$step='Lease'
 # Each finished step is recorded once in the log and printed once ("Step <name>: <note>").
 $pass={param([string]$note) $record.steps+=[ordered]@{name=$step;result='Passed';utc=[datetime]::UtcNow.ToString('o')}; if($note){Write-TestVmSlotResetLine "Step ${step}: $note"}}
 try {
  Write-TestVmLease $Plan.LeasePath $lease
  $v=Read-TestVmLease $Plan.LeasePath
  $step='Restore'
  # Before the restore too: a restore that fails can leave the VM running. It does not stop the restore;
  # the Disconnect step after the restore is the strict one.
  try{Disconnect-TestVmNetwork $context $OperationTimeoutSeconds}catch{Write-TestVmSlotResetLine 'Step Restore: the disconnect before the restore failed.'}
  Invoke-TestVmOperationLocked Restore $context $OperationTimeoutSeconds|Out-Null
  & $pass 'the baseline is restored.'
  $step='Disconnect'
  Disconnect-TestVmNetwork $context $OperationTimeoutSeconds
  & $pass 'no network adapter is connected.'
  $step='RemoveCheckpoints'
  $outcomes=@(Invoke-TestVmRunCheckpointRemovalLocked $v $s.VmId $s.BaselineCheckpointId $Plan.LeasePath $token $Plan.Generation $context $OperationTimeoutSeconds)
  $record.removal=@($outcomes)
  foreach($o in $outcomes){Write-TestVmSlotResetLine ("Step RemoveCheckpoints: $($o.name): $($o.disposition)"+$(if($o.disposition -eq 'Retained'){" ($($o.reason)); the checkpoint stays"}else{''})+'.')}
  & $pass
  $step='Start'
  Invoke-TestVmOperationLocked Ready $context $BootTimeoutSeconds|Out-Null
  & $pass 'the VM is running.'
  $step='Verify'
  Invoke-TestVmBaselineVerification (New-TestVmStandardBaselineVerifier -VmId $s.VmId -SlotsPath $s.SlotsPath) $context $BootTimeoutSeconds
  $record.verifier=[ordered]@{passed=$true}; & $pass 'the standard verifier passed.'
  $step='Release'
  $null=Assert-TestVmGrant $s.VmId $Plan.LeasePath $token $Plan.Generation $s.BaselineCheckpointId -ReturnOperation
  Write-TestVmJournal (Join-Path (Get-TestVmStateRoot) "$($s.VmId).json") @{State='Clean';CheckpointId=[string]$s.BaselineCheckpointId;Artifacts=$logDir}
  $v.state='Available';$v.token='';$v.evidence_paths=@($logDir)
  $v.last_operator_reset.result='Released';$v.last_operator_reset.finished_utc=[datetime]::UtcNow.ToString('o')
  Write-TestVmLease $Plan.LeasePath $v
  & $pass; $record.result='Released'
 } catch {
  $record.result='Blocked';$record.failed_step=$step;$record.failure=Get-TestVmSlotResetFailureDetail $_.Exception
  if($step -eq 'Verify'){$record.failed_check=Get-TestVmSlotResetFailedCheck $logDir;$record.verifier=[ordered]@{passed=$false;failed_check=$record.failed_check}}
  $record.steps+=[ordered]@{name=$step;result='Failed';utc=[datetime]::UtcNow.ToString('o')}
  try {
   if(-not $v){$v=[pscustomobject]$lease}
   $v.state='Blocked';$v.token=''
   $v.last_operator_reset.result='Blocked';$v.last_operator_reset.failed_step=$step;$v.last_operator_reset.finished_utc=[datetime]::UtcNow.ToString('o')
   Write-TestVmLease $Plan.LeasePath $v
  } catch {$record.failure=[string]$record.failure+'; the Blocked lease write also failed'}
 } finally {
  $record.after=Get-TestVmSlotResetAfter $s $OperationTimeoutSeconds
  $record.finished_utc=[datetime]::UtcNow.ToString('o')
  Write-TestVmJournal $logFile $record
 }
 [pscustomobject]@{Record=$record;LogFile=$logFile}
}

function Write-TestVmSlotResetResult($Record,[string]$LogFile) {
 $a=$Record.after
 Write-TestVmSlotResetLine "Result: lease $($a.lease_state), generation $($a.generation), no grant. Journal $($a.journal). VM $($a.vm_state), current parent $($a.vm_parent)."
 Write-TestVmSlotResetLine ('Checkpoints now: '+(@($a.checkpoints|ForEach-Object {$_.name}) -join ', ')+'.')
 Write-TestVmSlotResetLine "Log: $LogFile"
}

function Invoke-TestVmSlotReset {
 param(
  [Parameter(Mandatory)][string]$Slot,
  [switch]$Force,
  [string]$SlotsPath=(Get-TestVmLabSettingsPath),
  [string]$LogRoot=(Join-Path $env:LOCALAPPDATA 'Vilya\Lab\resets'),
  [string]$CredentialPath,
  [ValidateRange(1,86400)][int]$OperationTimeoutSeconds=300,
  [ValidateRange(1,86400)][int]$BootTimeoutSeconds=600
 )
 Assert-TestVmSlotResetHost
 if($Slot -notmatch '^[0-9]{2}$'){throw "Reset refused: slot '$Slot' is not a two-digit slot number."}
 # The reset takes the VM, the baseline and the guest user from the file, so the file must have passed the slot check (#500).
 try{$settings=Assert-TestVmLabSettingsChecked $SlotsPath}catch{throw "Reset refused: $($_.Exception.Message)"}
 $entries=@($settings.Data.slots|Where-Object {[string]$_.slot -ceq $Slot})
 if($entries.Count -ne 1){throw "Reset refused: slot $Slot is not in lab-slots.json."}
 $info=Get-TestVmLabSlot ([guid][string]$entries[0].vm_id) $SlotsPath
 $info|Add-Member -NotePropertyName SlotsPath -NotePropertyValue $SlotsPath
 if(-not $CredentialPath){$CredentialPath=Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$($info.VmId).bin"}
 try {$credential=Get-TestVmCredentialFile $CredentialPath $info.GuestUser $info.VmId}
 catch {throw "Reset refused: the protected guest credential of slot $Slot does not load from $CredentialPath. The reset asks for no password. Run the approved credential setup first."}
 $lock=Enter-TestVmSlotResetLock $info.VmId
 try {
  $plan=Get-TestVmSlotResetPlan $info -Force:$Force $OperationTimeoutSeconds
  Write-TestVmSlotResetPlan $plan $lock.Abandoned
  $outcome=Invoke-TestVmSlotResetChange $plan $lock.Abandoned $LogRoot $credential $CredentialPath $OperationTimeoutSeconds $BootTimeoutSeconds
 } finally {$lock.Mutex.ReleaseMutex();$lock.Mutex.Dispose()}
 $r=$outcome.Record
 $r['lab_settings_sha256']=$settings.Sha256
 Write-TestVmJournal $outcome.LogFile $r
 Write-TestVmSlotResetResult $r $outcome.LogFile
 if($r.result -ne 'Released'){
  $check=if($r.failed_check){", check $($r.failed_check)"}else{''}
  throw "Reset failed at step $($r.failed_step) ($($r.failure)$check). The lease is Blocked with no grant. Run Reset-LabSlot.ps1 again. Log: $($outcome.LogFile)"
 }
 [pscustomobject]@{Slot=$Slot;State=$r.after.lease_state;Generation=$r.after.generation;VmState=$r.after.vm_state;Checkpoints=@($r.after.checkpoints|ForEach-Object {$_.name});LogFile=$outcome.LogFile}
}
