# Operator reset of one lab slot (#429): cases S1-S15 of the verify plan (#429 comment 7922251117).
# Fake Hyper-V commands, an in-process fake job and a temporary state root. It needs no VM and no elevation.
# The real transport, lease, lock and checkpoint removal code run unchanged. -Only runs the named cases.
param([string[]]$Only)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.BaselineVerifier.ps1"
# Without the reset file (master before #429) each case fails on its own.
$resetSource=Join-Path $PSScriptRoot 'TestVm.SlotReset.ps1'
if(Test-Path -LiteralPath $resetSource){. $resetSource}
$entry=Join-Path $PSScriptRoot 'Reset-LabSlot.ps1'
$root=Join-Path $env:TEMP ('vilya-slotreset-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root -Force|Out-Null
function Get-TestVmStateRoot {Join-Path $root 'state'}
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
function Assert($Condition,[string]$Message){if(-not $Condition){throw "Assertion failed: $Message"}}
function DeniedFor([scriptblock]$Action,[string]$Pattern){$message='';try{& $Action|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match $Pattern) "Expected denial matching '$Pattern'; observed '$message'"}

# The one free-space measurement, replaced and counted.
$script:freeBytes=[long]500GB;$script:freeCalls=0
function Get-TestVmFreeSpace($VmId){$script:freeCalls++;[pscustomobject]@{Volume='C:\';FreeBytes=[long]$script:freeBytes}}

# One fixture table. The verifier reads it through a global name, because the engine re-creates the verifier from its text.
$F=@{};$global:VilyaSlotResetFixture=$F

# In-process fake job: the real transport and verification code run their job script blocks here.
function Start-Job {param([object[]]$ArgumentList,[scriptblock]$ScriptBlock) $job=[pscustomobject]@{State='Completed';Output=@()};try{$job.Output=@(& $ScriptBlock @ArgumentList)}catch{$job.State='Failed'};$job}
function Wait-Job {param($Job,$Timeout) $Job}
function Receive-Job {param($Job,$ErrorAction) $Job.Output}
function Remove-Job {param($Job,[switch]$Force,$ErrorAction)}
function Import-Module {param($Name,$ErrorAction)}

# Fake Hyper-V and PowerShell Direct. Each change goes to one ordered log per case.
function New-Snap([guid]$Id,[string]$Name,$Parent){[pscustomobject]@{Id=$Id;Name=$Name;ParentSnapshotId=$(if($Parent){[guid]$Parent}else{$null});HardDrives=@()}}
function Write-HvLog([string]$Line){$F.Log.Add($Line)|Out-Null}
function Get-VM {param($Id,$ErrorAction) if($F.VmMissing){throw 'Fixture VM absent'};[pscustomobject]@{Id=$F.VmId;Name=$F.VmName;State=$F.State;ParentSnapshotId=$F.Parent;Status='Operating normally';OperationalStatus=@('Ok');HardDrives=@();Heartbeat='OkApplicationsHealthy'}}
function Get-VMSnapshot {param($VM,$ErrorAction) @($F.Snaps)}
# #436: one adapter. $F.Switch is its connection.
function Get-VMNetworkAdapter {param($VM,$VMSnapshot,$ErrorAction) [pscustomobject]@{SwitchName=$(if(-not $VMSnapshot){$F.Switch})}}
function Disconnect-VMNetworkAdapter {param($VMNetworkAdapter) if($F.Fail -eq 'DisconnectOnce'){$F.Fail='';throw 'Fixture disconnect failure'};Write-HvLog 'Disconnect';$F.Switch=''}
function Stop-VM {param($VM,[switch]$TurnOff,[switch]$Force) Write-HvLog 'Stop';$F.State='Off'}
function Restore-VMSnapshot {param($VMSnapshot,[switch]$Confirm) if($F.Fail -eq 'Restore'){throw 'Fixture restore failure'};Write-HvLog ('Restore:'+$VMSnapshot.Name);$F.Parent=$VMSnapshot.Id;$F.State='Off';if($F.SavedSwitch){$F.Switch=$F.SavedSwitch}}
function Start-VM {param($VM) if($F.Fail -eq 'Start'){throw 'Fixture start failure'};Write-HvLog 'Start';$F.State='Running'}
function Remove-VMSnapshot {param($VMSnapshot,[switch]$Confirm) Write-HvLog ('Remove:'+$VMSnapshot.Name);if($F.Fail -eq 'Remove'){throw 'Fixture removal failure'};if($F.Fail -eq 'Stuck'){return};$F.Snaps=@($F.Snaps|Where-Object {$_.Id -ne $VMSnapshot.Id})}
function New-PSSession {param($VMId,$Credential,$ErrorAction) 'fixture-session'}
function Remove-PSSession {param($Session)}
function Invoke-Command {param($Session,$ScriptBlock,$ArgumentList,$ErrorAction) if($null -eq $ArgumentList){& $ScriptBlock}else{& $ScriptBlock @ArgumentList}}

# Each transport call is counted, then the real transport runs.
$script:realTransport=${function:Invoke-TestVmOperationLocked}
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){$F.Transport.Add([string]$Action)|Out-Null;& $script:realTransport $Action $Context $TimeoutSeconds}

# Fake standard verifier: it passes only on a Running VM at the baseline, and it must not receive the token.
$script:verifier={param($c)
 $f=$global:VilyaSlotResetFixture;$f.Log.Add('Verify')|Out-Null
 $pass=($f.State -eq 'Running' -and [string]$f.Parent -eq [string]$c.CheckpointId -and -not $c.ContainsKey('Token'))
 if($f.VerifyQueue.Count){$pass=$pass -and [bool]$f.VerifyQueue.Dequeue()}
 [ordered]@{Verifier='fixture';Passed=$pass;FailedCheck=$(if($pass){$null}else{'Heartbeat'})}|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $c.ArtifactsPath ('baseline-verification-'+[datetime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')+'.json'))
 $pass}
function New-TestVmStandardBaselineVerifier {param($VmId,$SlotsPath) $script:verifier}

# Host facts are inputs. The real function stays available for the S9 checks.
$script:realFacts=${function:Get-TestVmSlotResetHostFacts}
function Get-TestVmSlotResetHostFacts {[pscustomobject]@{Elevated=$F.Facts.Elevated;NonInteractive=@($F.Facts.NonInteractive);CallerScripts=@($F.Facts.CallerScripts)}}

# A slot with clean-windows above the baseline and the named checkpoints below it (a chain with -Chain).
function New-Fixture([string[]]$Below=@(),[switch]$Chain,[string]$HostId=$env:COMPUTERNAME){
 $case=Join-Path $root ([guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Path $case|Out-Null
 $F.VmId=[guid]::NewGuid();$F.BaselineId=[guid]::NewGuid();$F.CleanId=[guid]::NewGuid();$F.VmName='narya-lab-fixture-01';$F.BaselineName='baseline-fixture'
 $F.Snaps=@((New-Snap $F.CleanId 'clean-windows' $null),(New-Snap $F.BaselineId $F.BaselineName $F.CleanId))
 $parent=$F.BaselineId
 foreach($name in $Below){$id=[guid]::NewGuid();$F.Snaps=@($F.Snaps)+@(New-Snap $id $name $parent);if($Chain){$parent=$id}}
 $F.Parent=@($F.Snaps)[-1].Id;$F.State='Off';$F.Fail='';$F.VmMissing=$false;$F.Switch='';$F.SavedSwitch=''
 $F.Log=[Collections.ArrayList]::new();$F.Transport=[Collections.ArrayList]::new();$F.VerifyQueue=[Collections.Queue]::new()
 $F.Facts=@{Elevated=$true;NonInteractive=@();CallerScripts=@()}
 $F.LogRoot=Join-Path $case 'resets';$F.SlotsPath=Join-Path $case 'lab-slots.json';$F.CredentialPath=Join-Path $case 'credentials\fixture.bin'
 [ordered]@{version=1;host_id=$HostId;guest_user='lab-admin';slots=@([ordered]@{slot='01';vm_id=[string]$F.VmId;vm_name=$F.VmName;baseline_checkpoint_id=[string]$F.BaselineId;baseline_checkpoint_name=$F.BaselineName;guest_computer_name=$null})}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $F.SlotsPath -Encoding UTF8
 # The record of a passed slot check (#500).
 Write-TestVmLabCheckRecord $F.SlotsPath (Get-FileHash -LiteralPath $F.SlotsPath).Hash
 Save-TestVmCredentialFile $F.CredentialPath ([pscredential]::new('lab-admin',(ConvertTo-SecureString 'fixture-only' -AsPlainText -Force))) $F.VmId
 $F.LeasePath=Get-TestVmLeasePath $F.VmId
}
function Set-FixtureLease([string]$State,[datetime]$Expires=[datetime]::UtcNow.AddHours(-1),[long]$Generation=7){
 $F.OldToken='fixturetoken'+[guid]::NewGuid().ToString('N');$F.OldGeneration=$Generation
 Write-TestVmLease $F.LeasePath ([ordered]@{version=1;host_id=$env:COMPUTERNAME;vm_id=[string]$F.VmId;owner_repo='fixture/repo';issue='424';session='fixture-session';run='fixture-run';token=$F.OldToken;generation=$Generation;expires_utc=$Expires.ToUniversalTime().ToString('o');baseline_checkpoint_id=[string]$F.BaselineId;state=$State;evidence_paths=@()})
}
function Set-DirtyJournal {Write-TestVmJournal (Join-Path (Get-TestVmStateRoot) "$($F.VmId).json") @{State='Dirty';RunId='fixture-run';CheckpointId=[string]$F.BaselineId}}
function Invoke-Reset([switch]$Force,[string]$Slot='01'){
 $script:resetResult=$null;$script:resetError=''
 $info=@(& {try{$script:resetResult=Invoke-TestVmSlotReset -Slot $Slot -Force:$Force -SlotsPath $F.SlotsPath -LogRoot $F.LogRoot -CredentialPath $F.CredentialPath -OperationTimeoutSeconds 7 -BootTimeoutSeconds 10}catch{$script:resetError=$_.Exception.Message}} 6>&1)
 [pscustomobject]@{Output=(@($info|ForEach-Object {[string]$_}) -join "`n");Error=$script:resetError;Result=$script:resetResult}
}
function Get-LeaseHash {if(Test-Path -LiteralPath $F.LeasePath){(Get-FileHash -LiteralPath $F.LeasePath).Hash}else{'absent'}}
function Get-SnapNames {@($F.Snaps|ForEach-Object {$_.Name}) -join ','}
function Assert-Refused($Result,[string]$Pattern){Assert ($Result.Error -match $Pattern) "Expected refusal matching '$Pattern'; observed '$($Result.Error)'"}
function Assert-Unchanged([string]$LeaseHash,[string]$Why,[switch]$NoTransport){
 Assert ((Get-LeaseHash) -eq $LeaseHash) "${Why}: the lease file is unchanged"
 Assert (-not (Test-Path -LiteralPath $F.LogRoot)) "${Why}: no log folder"
 Assert (@($F.Log).Count -eq 0) "${Why}: no Hyper-V change; observed '$(@($F.Log) -join ',')'"
 if($NoTransport){Assert (@($F.Transport).Count -eq 0) "${Why}: no transport call; observed '$(@($F.Transport) -join ',')'"}
}
function Assert-Released($Result,[long]$Generation,[string]$Why){
 Assert (-not $Result.Error) "${Why}: the reset passes; observed '$($Result.Error)'"
 $v=Read-TestVmLease $F.LeasePath
 Assert ($v.state -eq 'Available' -and $v.token -eq '' -and $v.generation -eq $Generation) "${Why}: lease Available, generation $Generation, empty token; observed $($v.state), $($v.generation)"
 $journal=Get-Content -LiteralPath (Join-Path (Get-TestVmStateRoot) "$($F.VmId).json") -Raw|ConvertFrom-Json
 Assert ($journal.State -eq 'Clean' -and $journal.CheckpointId -eq [string]$F.BaselineId) "${Why}: Clean journal at the baseline"
 Assert ($F.State -eq 'Running' -and [string]$F.Parent -eq [string]$F.BaselineId) "${Why}: VM Running on the baseline"
 Assert ($Result.Result.State -eq 'Available' -and $Result.Result.VmState -eq 'Running' -and $Result.Result.Generation -eq $Generation) "${Why}: the result object"
}
function Assert-Blocked($Result,[string]$Step,[long]$Generation,[string]$Why){
 Assert ($Result.Error -match "Reset failed at step $Step" -and $Result.Error -match 'The lease is Blocked with no grant') "${Why}: failure names step $Step; observed '$($Result.Error)'"
 $v=Read-TestVmLease $F.LeasePath
 Assert ($v.state -eq 'Blocked' -and $v.token -eq '' -and $v.generation -eq $Generation) "${Why}: lease Blocked, generation $Generation, empty token; observed $($v.state), $($v.generation)"
 Assert ($v.last_operator_reset.result -eq 'Blocked' -and $v.last_operator_reset.failed_step -eq $Step) "${Why}: the status shows the failed reset"
 Assert ($Result.Output -match 'Result: lease Blocked') "${Why}: the output shows the Blocked lease"
}
# A child process holds the VM lock. With -Abandon it exits without a release. The parent keeps a handle, so the lock object stays.
function Start-LockHolder([guid]$VmId,[switch]$Abandon){
 $ready=Join-Path $root "$VmId.ready"
 $tail=if($Abandon){'[Environment]::Exit(0)'}else{'Start-Sleep -Seconds 60'}
 $command="`$m=[Threading.Mutex]::new(`$false,'Global\NaryaTestVm-$VmId');`$null=`$m.WaitOne(0);Set-Content -LiteralPath '$ready' -Value 1;$tail"
 $handle=[Threading.Mutex]::new($false,"Global\NaryaTestVm-$VmId")
 $process=Start-Process powershell.exe -ArgumentList ('-NoProfile -NonInteractive -EncodedCommand '+[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))) -WindowStyle Hidden -PassThru
 $timer=[Diagnostics.Stopwatch]::StartNew();while(-not (Test-Path -LiteralPath $ready) -and $timer.Elapsed.TotalSeconds -lt 30){Start-Sleep -Milliseconds 100}
 Assert (Test-Path -LiteralPath $ready) 'The lock holder started'
 if($Abandon){$process.WaitForExit()}
 [pscustomobject]@{Process=$process;Handle=$handle}
}

$cases=[ordered]@{
 S1DisconnectFailsBeforeRestore={
  New-Fixture;Set-FixtureLease Blocked;$F.Switch='fixture-isolated';$F.Fail='DisconnectOnce'
  $r=Invoke-Reset
  Assert (($F.Log -join ',') -match '^Restore:baseline-fixture,Disconnect,Start,Verify$' -and $r.Output -match 'the disconnect before the restore failed' -and $r.Output -match 'Result: lease Available') "The restore runs and the reset releases; observed '$($F.Log -join ',')'"
 }
 S1BlockedChainOrder={
  New-Fixture -Below 'run-a','run-b' -Chain;Set-FixtureLease Blocked;$F.Switch='fixture-isolated';$F.SavedSwitch='fixture-isolated'
  $r=Invoke-Reset
  Assert-Released $r 8 'S1'
  Assert ((@($F.Log) -join ',') -eq 'Disconnect,Restore:baseline-fixture,Disconnect,Remove:run-b,Remove:run-a,Start,Verify') "Order disconnect, restore, disconnect, child, parent, start, verify; observed '$(@($F.Log) -join ',')'"
  Assert ((Get-SnapNames) -eq 'clean-windows,baseline-fixture') "Only clean-windows and the baseline remain; observed '$(Get-SnapNames)'"
  Assert ($r.Output -match 'Keep: clean-windows \(an ancestor of the baseline\)' -and $r.Output -match 'Delete: run-a' -and $r.Output -match 'Delete: run-b') 'The output names each checkpoint kept and deleted'
  Assert ($r.Output -match 'Checkpoints now: clean-windows, baseline-fixture\.' -and $r.Output -match 'Result: lease Available, generation 8') 'The output prints the result'
  $log=Get-Content -LiteralPath $r.Result.LogFile -Raw|ConvertFrom-Json
  Assert ($log.result -eq 'Released' -and @($log.removal).Count -eq 2 -and $log.before.lease.state -eq 'Blocked' -and $log.after.lease_state -eq 'Available' -and @($log.after.checkpoints).Count -eq 2) 'The log holds the state before, each removal and the state after'
 }
 S2ExpiredReservedUnrecorded={
  New-Fixture -Below 'stray';Set-FixtureLease Reserved
  $r=Invoke-Reset
  Assert-Released $r 8 'S2'
  Assert ((@($F.Log) -join ',') -match 'Remove:stray' -and (Get-SnapNames) -eq 'clean-windows,baseline-fixture') 'A checkpoint that no lease records is removed'
 }
 S3UnexpiredReservedNeedsForce={
  New-Fixture -Below 'run-a';$expires=[datetime]::UtcNow.AddHours(2);Set-FixtureLease Reserved -Expires $expires;$before=Get-LeaseHash
  $r=Invoke-Reset
  Assert-Refused $r 'unexpired Reserved lease\. Owner fixture/repo, issue 424, expires '
  Assert ($r.Error -match [regex]::Escape($expires.ToUniversalTime().ToString('o'))) 'The refusal prints the expiry'
  Assert-Unchanged $before 'S3' -NoTransport
  $r=Invoke-Reset -Force
  Assert-Released $r 8 'S3 with -Force'
  Assert ($r.Output -match 'Force: yes' -and $r.Output -match 'Lease: Reserved, generation 7, owner fixture/repo, issue 424') 'The output prints the forced lease'
 }
 S4OldGrantFails={
  New-Fixture -Below 'run-a';Set-FixtureLease Reserved -Expires ([datetime]::UtcNow.AddHours(2))
  $old=$F.OldToken
  $null=Assert-TestVmGrant $F.VmId $F.LeasePath $old 7 $F.BaselineId
  $r=Invoke-Reset -Force
  Assert-Released $r 8 'S4'
  DeniedFor {Assert-TestVmGrant $F.VmId $F.LeasePath $old 7 $F.BaselineId} 'Grant invalid'
  DeniedFor {Assert-TestVmGrant $F.VmId $F.LeasePath $old 8 $F.BaselineId} 'Grant invalid'
  $next=New-TestVmReservation $F.VmId $F.BaselineId fixture/repo 430 fixture next ([datetime]::UtcNow.AddHours(1))
  Assert ($next.Generation -eq 9) 'A new reservation follows the reset generation'
  DeniedFor {Assert-TestVmGrant $F.VmId $F.LeasePath $old 7 $F.BaselineId} 'Grant invalid'
 }
 S5LiveHolderRefused={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked;$before=Get-LeaseHash
  $holder=Start-LockHolder $F.VmId
  try {
   $r=Invoke-Reset -Force
   Assert-Refused $r 'a live process holds the VM lock\. Wait until it ends; -Force does not override a live holder\.'
   Assert-Unchanged $before 'S5' -NoTransport
  } finally {if(-not $holder.Process.HasExited){Stop-Process -Id $holder.Process.Id -Force};$holder.Process.WaitForExit()}
  try {
   # The ended holder left an abandoned lock. The next reset continues.
   $r=Invoke-Reset
   Assert-Released $r 8 'S5 after the holder ended'
   Assert ($r.Output -match 'Lock: abandoned by a process that ended') 'The output records the abandoned lock'
  } finally {$holder.Handle.Dispose()}
 }
 S6AbandonedLock={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked
  $holder=Start-LockHolder $F.VmId -Abandon
  try {
   DeniedFor {Enter-TestVmLock $F.VmId} 'Abandoned mutex'
   $holder.Handle.Dispose();$holder=Start-LockHolder $F.VmId -Abandon
   $r=Invoke-Reset
   Assert-Released $r 8 'S6'
   $log=Get-Content -LiteralPath $r.Result.LogFile -Raw|ConvertFrom-Json
   Assert ($log.abandoned_lock -eq $true -and (Read-TestVmLease $F.LeasePath).last_operator_reset.abandoned_lock -eq $true) 'The log and the status record the abandoned lock'
  } finally {$holder.Handle.Dispose()}
 }
 S7VerifierFalseThenAgain={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked;$F.VerifyQueue.Enqueue($false)
  $r=Invoke-Reset
  Assert-Blocked $r 'Verify' 8 'S7'
  Assert ($r.Error -match 'check Heartbeat') "The failure names the check; observed '$($r.Error)'"
  $r=Invoke-Reset
  Assert-Released $r 9 'S7 second run'
 }
 S8StepFailuresThenAgain={
  foreach($case in @(@{Fail='Restore';Step='Restore'},@{Fail='Start';Step='Start'},@{Fail='Remove';Step='RemoveCheckpoints'},@{Fail='Stuck';Step='RemoveCheckpoints'})){
   New-Fixture -Below 'run-a';Set-FixtureLease Blocked;$F.Fail=$case.Fail
   $r=Invoke-Reset
   Assert-Blocked $r $case.Step 8 "S8 $($case.Fail)"
   $F.Fail=''
   $r=Invoke-Reset
   Assert-Released $r 9 "S8 $($case.Fail) second run"
  }
 }
 S9HostRefusals={
  foreach($case in @(@{Name='elevation';Set={$F.Facts.Elevated=$false};Pattern='Reset refused: the process is not elevated\.'},
                     @{Name='interactive';Set={$F.Facts.NonInteractive=@('PowerShell started with -NonInteractive')};Pattern='Reset refused: the host is non-interactive \(PowerShell started with -NonInteractive\)\.'},
                     @{Name='caller';Set={$F.Facts.CallerScripts=@('C:\work\worker-cycle.ps1')};Pattern='Reset refused: it was called by a script \(worker-cycle\.ps1\)\.'})){
   New-Fixture -Below 'run-a';Set-FixtureLease Blocked;$before=Get-LeaseHash;& $case.Set
   $r=Invoke-Reset -Force
   Assert-Refused $r $case.Pattern
   Assert ($r.Error -match 'Only the operator runs this command') "S9 $($case.Name): the refusal names the operator rule"
   Assert-Unchanged $before "S9 $($case.Name)" -NoTransport
  }
  # The real entry, called by this script, refuses. The refusal comes before any state read.
  Assert (Test-Path -LiteralPath $entry) 'The entry Reset-LabSlot.ps1 exists'
  $global:LASTEXITCODE=0
  $text=@(& $entry -Slot 01 6>&1|ForEach-Object {[string]$_}) -join "`n"
  Assert ($LASTEXITCODE -eq 1 -and $text -match 'it was called by a script \(Test-TestVmSlotReset\.ps1\)') "The real entry refuses a calling script; observed exit $LASTEXITCODE '$text'"
  # The real host facts see this script as a caller, and a -NonInteractive process as non-interactive.
  $facts=& $script:realFacts
  Assert (@($facts.CallerScripts) -contains [IO.Path]::GetFullPath($PSCommandPath)) 'The real facts name this script as a caller'
  $child=@(& powershell.exe -NoProfile -NonInteractive -Command ". '$resetSource'; (Get-TestVmSlotResetHostFacts).NonInteractive -join ';'") -join ' '
  Assert ($child -match 'PowerShell started with -NonInteractive') "The real facts detect -NonInteractive; observed '$child'"
 }
 S10NoTokenInLogOrOutput={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked
  $script:tokens=[Collections.ArrayList]::new();$null=$script:tokens.Add($F.OldToken)
  $script:realWrite=${function:Write-TestVmLease}
  # Each token that a lease write carries is collected, then the real write runs.
  Set-Item -Path function:script:Write-TestVmLease -Value {param($Path,$Value) $t=if($Value -is [Collections.IDictionary]){[string]$Value['token']}elseif($Value.PSObject.Properties['token']){[string]$Value.token}else{''};if($t){$null=$script:tokens.Add($t)};& $script:realWrite $Path $Value}
  try {
   $F.VerifyQueue.Enqueue($false);$failed=Invoke-Reset;$passed=Invoke-Reset
  } finally {Set-Item -Path function:script:Write-TestVmLease -Value $script:realWrite}
  $tokens=$script:tokens
  Assert ($failed.Error -and -not $passed.Error) 'One failed and one passed reset'
  Assert (@($tokens|Select-Object -Unique).Count -ge 3) 'The fixture token and two reset grant tokens were written'
  $files=@(Get-ChildItem -LiteralPath $F.LogRoot -Recurse -File)
  Assert ($files.Count -ge 4) 'The log folders hold files'
  $status=Get-TestVmReservation $F.VmId|ConvertTo-Json -Depth 8
  foreach($token in @($tokens|Select-Object -Unique)){
   foreach($file in $files){Assert (-not (Select-String -LiteralPath $file.FullName -SimpleMatch $token -Quiet)) "No token in $($file.Name)"}
   Assert (-not $failed.Output.Contains($token) -and -not $failed.Error.Contains($token) -and -not $passed.Output.Contains($token) -and -not $status.Contains($token)) 'No token in the output or the status'
  }
 }
 S11StatusShowsReset={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked
  $r=Invoke-Reset
  Assert-Released $r 8 'S11'
  $status=Get-TestVmReservation $F.VmId
  Assert ($status.PSObject.Properties['last_operator_reset'] -and $status.last_operator_reset) 'The status has last_operator_reset'
  $last=$status.last_operator_reset
  Assert ($last.result -eq 'Released' -and $last.force -eq $false -and $last.generation -eq 8 -and $last.utc -and $last.finished_utc) 'The status shows the result, the force value, the generation and the time'
  Assert ($last.ended.state -eq 'Blocked' -and $last.ended.generation -eq 7 -and $last.ended.owner_repo -eq 'fixture/repo' -and $last.ended.issue -eq '424') 'The status shows the ended state, generation and owner'
  Assert ((Test-Path -LiteralPath $last.log_path) -and -not ($status.PSObject.Properties.Name -contains 'token')) 'The status names the log path and holds no token'
  $null=New-TestVmReservation $F.VmId $F.BaselineId fixture/repo 430 fixture later ([datetime]::UtcNow.AddHours(1))
  $later=Get-TestVmReservation $F.VmId
  Assert ($later.state -eq 'Reserved' -and $later.generation -eq 9 -and $later.last_operator_reset -and $later.last_operator_reset.utc -eq $last.utc) 'A later reservation keeps last_operator_reset'
  $reconciled=Reconcile-TestVmReservation $F.VmId
  Assert ($reconciled.last_operator_reset -and $reconciled.last_operator_reset.utc -eq $last.utc) 'Reconcile shows it too'
 }
 S12IdentityRefusals={
  foreach($case in @(@{Name='slot';Pattern='slot 07 is not in lab-slots\.json';Slot='07'},
                     @{Name='host';Pattern='lab-slots\.json names host OTHER-HOST; this host is ';Host='OTHER-HOST'},
                     @{Name='vm name';Pattern="the VM with ID .* is not named 'narya-lab-fixture-01'";Set={$F.VmName='narya-lab-renamed'}},
                     @{Name='vm absent';Pattern='the VM .* of slot 01 cannot be read';Set={$F.VmMissing=$true}},
                     @{Name='baseline absent';Pattern='the baseline checkpoint .* of slot 01 is absent on the VM';Set={$F.Snaps=@($F.Snaps|Where-Object {$_.Id -ne $F.BaselineId})}},
                     @{Name='baseline renamed';Pattern="the baseline checkpoint .* is named 'renamed', not 'baseline-fixture'";Set={$F.Snaps=@($F.Snaps|ForEach-Object {if($_.Id -eq $F.BaselineId){New-Snap $_.Id 'renamed' $F.CleanId}else{$_}})}},
                     @{Name='credential';Pattern='the protected guest credential of slot 01 does not load from .*The reset asks for no password';Set={Remove-Item -LiteralPath $F.CredentialPath}})){
   $hostId=if($case.ContainsKey('Host')){$case.Host}else{$env:COMPUTERNAME}
   New-Fixture -Below 'run-a' -HostId $hostId;Set-FixtureLease Blocked;$before=Get-LeaseHash
   if($case.ContainsKey('Set')){& $case.Set}
   $slot=if($case.ContainsKey('Slot')){$case.Slot}else{'01'}
   $r=Invoke-Reset -Force -Slot $slot
   Assert-Refused $r ('Reset refused: '+$case.Pattern)
   Assert-Unchanged $before "S12 $($case.Name)"
  }
 }
 S13UnreadableAndAbsentLease={
  New-Fixture -Below 'run-a';New-Item -ItemType Directory -Path (Get-TestVmStateRoot) -Force|Out-Null
  $secret='unreadabletoken'+[guid]::NewGuid().ToString('N')
  ('{"version":1,"state":"Damaged","token":"'+$secret+'","generation":4}')|Set-Content -LiteralPath $F.LeasePath -Encoding UTF8
  $before=Get-LeaseHash
  $r=Invoke-Reset
  Assert-Refused $r 'the lease file of slot 01 cannot be read\. Run again with -Force to replace it\.'
  Assert-Unchanged $before 'S13 unreadable' -NoTransport
  $r=Invoke-Reset -Force
  Assert-Released $r 1 'S13 unreadable with -Force'
  $copy=Join-Path (Split-Path $r.Result.LogFile) 'lease-before-unreadable.txt'
  Assert ((Test-Path -LiteralPath $copy) -and -not (Select-String -LiteralPath $copy -SimpleMatch $secret -Quiet) -and (Select-String -LiteralPath $copy -SimpleMatch '"Damaged"' -Quiet)) 'The old file is copied to the log folder without its token'
  New-Fixture -Below 'run-a'
  $r=Invoke-Reset
  Assert-Released $r 1 'S13 absent lease'
  Assert ($r.Output -match 'Lease: absent\.') 'The output names the absent lease'
 }
 S14SideBranchAndDirtyJournal={
  New-Fixture -Below 'run-a';$F.Snaps=@($F.Snaps)+@(New-Snap ([guid]::NewGuid()) 'side-branch' $F.CleanId);Set-FixtureLease Blocked;Set-DirtyJournal
  $r=Invoke-Reset
  Assert-Released $r 8 'S14'
  Assert ((Get-SnapNames) -eq 'clean-windows,baseline-fixture,side-branch') "A checkpoint that is not below the baseline stays; observed '$(Get-SnapNames)'"
  Assert ($r.Output -match 'Keep: side-branch \(not below the baseline\)') 'The output names the kept side branch'
  $journalAt=$r.Output.IndexOf('Journal: Dirty, run fixture-run.');$firstChange=$r.Output.IndexOf('Step Restore')
  Assert ($journalAt -ge 0 -and $firstChange -gt $journalAt) 'The Dirty journal is printed before the first change'
 }
 S16UncheckedSettingsRefused={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked;$before=Get-LeaseHash
  Add-Content -LiteralPath $F.SlotsPath -Value ' '
  $r=Invoke-Reset -Force
  Assert-Refused $r 'Reset refused: Lab settings .* are not the file that last passed the slot check on this computer\. Run the read-only slot check, Test-TestVmLabSlots\.ps1'
  Assert-Unchanged $before 'S16' -NoTransport
  Write-TestVmLabCheckRecord $F.SlotsPath (Get-FileHash -LiteralPath $F.SlotsPath).Hash
  $r=Invoke-Reset
  Assert-Released $r 8 'S16 after the slot check'
  $log=Get-Content -LiteralPath $r.Result.LogFile -Raw|ConvertFrom-Json
  Assert ($log.lab_settings_sha256 -ceq (Get-FileHash -LiteralPath $F.SlotsPath).Hash) 'The reset log holds the settings hash'
 }
 S15FreeSpaceDoesNotStopReset={
  New-Fixture -Below 'run-a';Set-FixtureLease Blocked;$script:freeBytes=[long]1GB;$script:freeCalls=0
  $r=Invoke-Reset
  Assert-Released $r 8 'S15'
  Assert ($script:freeCalls -eq 0) 'The reset runs no free-space gate'
  DeniedFor {New-TestVmReservation $F.VmId $F.BaselineId fixture/repo 430 fixture full ([datetime]::UtcNow.AddHours(1))} 'minimum is 40\.00 GB'
  $script:freeBytes=[long]500GB
  $next=New-TestVmReservation $F.VmId $F.BaselineId fixture/repo 430 fixture later ([datetime]::UtcNow.AddHours(1))
  Assert ($next.Generation -eq 9) 'A later reservation passes'
 }
}
$failed=0
try {
 foreach($name in @($cases.Keys)){
  if($Only -and $name -notin $Only){continue}
  $script:freeBytes=[long]500GB
  try {& $cases[$name];Write-Host "PASS $name"}
  catch {$failed++;Write-Host "FAIL $name : $($_.Exception.Message)"}
 }
} finally {
 Remove-Variable -Name VilyaSlotResetFixture -Scope Global -ErrorAction SilentlyContinue
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-slotreset-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
if($failed){Write-Host "$failed case(s) failed";exit 1}
Write-Host 'PASS operator slot reset: order, lease states, force, lock, verifier, step failures, host refusals, token, status, identity, unreadable lease, side branch and free space'
