# Finite private JobObject, adapted from reviewed generic Native.cs provenance.
function Get-TestVmSessionJobCount([IntPtr]$Job) {
 $account=New-Object 'VilyaTestVmSessionJob+ACCOUNT'
 if(-not [VilyaTestVmSessionJob]::QueryInformationJobObject($Job,1,[ref]$account,[uint32][Runtime.InteropServices.Marshal]::SizeOf($account),[IntPtr]::Zero)){throw 'Private Job accounting failed.'}
 [int]$account.ActiveProcesses
}
function Test-TestVmSessionSupervision($State) {
 try{Assert-TestVmSessionSupervision $State;return $true}catch{return $false}
}
function Assert-TestVmSessionSupervision($State) {
 if([datetime]::UtcNow -ge [datetime]::Parse($State.Plan.DeadlineUtc).ToUniversalTime()){throw 'Session finite deadline expired.'}
 $control=Read-TestVmSessionJson $State.ControlPath -DeadlineUtc ([datetime]::Parse($State.Plan.DeadlineUtc).ToUniversalTime())
 $parent=Get-Process -Id $control.SupervisorPid -ErrorAction Stop
 if($control.ControllerId -cne $State.ControllerId -or $control.PlanHash -ine $State.PlanHash -or $control.WorkerPid -ne $PID -or $parent.StartTime.ToUniversalTime() -ne [datetime]::Parse($control.SupervisorStartedUtc).ToUniversalTime() -or $control.Assigned -ne $true){throw 'Exact finite supervisor binding lost.'}
}
function Read-TestVmSessionPhase($Plan,[string]$ControllerId,[int]$WorkerPid,[long]$ArmTicks,[long]$PreviousTicks) {
 $phase=Read-TestVmSessionJson (Join-Path $Plan.ArtifactsPath 'phase.json') -DeadlineUtc ([datetime]::Parse($Plan.DeadlineUtc).ToUniversalTime())
 $now=[Diagnostics.Stopwatch]::GetTimestamp();$frequency=[Diagnostics.Stopwatch]::Frequency
 $limit=switch($phase.Phase){Entry {$Plan.BootTimeoutSeconds};Reserve {$Plan.OperationTimeoutSeconds};Eligibility {$Plan.PreflightTimeoutSeconds};Checkpoint {$Plan.OperationTimeoutSeconds};Scenario {$Plan.ScenarioPhaseTimeoutSeconds};Continuation {([datetime]::Parse($Plan.RestartDeadlineUtc).ToUniversalTime()-[datetime]::Parse($phase.ObservedUtc).ToUniversalTime()).TotalSeconds};Return {$Plan.ReturnTimeoutSeconds};VerifyTerminal {2*$Plan.OperationTimeoutSeconds+1};Finished {10};default {throw 'Unexpected finite phase.'}}
 if($phase.ControllerId -cne $ControllerId -or $phase.Pid -ne $WorkerPid -or $phase.VmId -ne $Plan.VmId -or $phase.SessionId -cne $Plan.SessionId -or $phase.RunId -cne $Plan.RunId -or $phase.Frequency -ne $frequency -or $phase.Ticks -lt $ArmTicks -or $phase.Ticks -lt $PreviousTicks -or $phase.Ticks -gt $now -or $phase.LimitSeconds -gt [math]::Ceiling($limit) -or ($now-[long]$phase.Ticks)/$frequency -ge $phase.LimitSeconds){throw 'Finite phase identity/QPC/deadline mismatch.'}
 $phase
}
function Read-TestVmSessionExitedChild($Plan,[string]$ControllerId,[int]$WorkerPid,[long]$ArmTicks,[long]$PreviousTicks,[int]$ExitCode) {
 # Always read the final atomic receipt AFTER HasExited. Never trust cached LastPhase.
 $phase=Read-TestVmSessionPhase $Plan $ControllerId $WorkerPid $ArmTicks $PreviousTicks
 $canonical=Read-TestVmSessionJson (Join-Path $Plan.ArtifactsPath 'canonical-terminal.json')
 if($ExitCode -ne 0 -or $phase.Phase -cne 'Finished' -or $canonical.VmId -ne $Plan.VmId -or $canonical.ControllerId -cne $ControllerId -or $canonical.Pid -ne $WorkerPid -or $canonical.SessionId -cne $Plan.SessionId -or $canonical.RunId -cne $Plan.RunId){throw 'Exited child terminal binding failed.'}
 $canonical
}
function Invoke-TestVmSessionSupervisor($Plan,[string]$PlanPath,[string]$PlanHash,[int]$ElevationRequests) {
 if(-not ('VilyaTestVmSessionJob' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TestVm.Session.Native.cs')}
 New-TestVmSessionDirectory $Plan.ArtifactsPath
 $id=[guid]::NewGuid().ToString('N');$controlPath=Join-Path $Plan.ArtifactsPath 'assigned.json'
 $supervisorStage='Assign'
 $job=[VilyaTestVmSessionJob]::CreateJobObject([IntPtr]::Zero,$null);$process=$null;$closed=$false;$canonical=$null;$wrapperError=$null;$zero=$false
 if($job -eq [IntPtr]::Zero){throw 'Private Job creation failed.'}
 try{
  $info=New-Object 'VilyaTestVmSessionJob+EXTENDED';$basic=New-Object 'VilyaTestVmSessionJob+BASIC';$basic.LimitFlags=0x2000;$info.BasicLimitInformation=$basic
  if(-not [VilyaTestVmSessionJob]::SetInformationJobObject($job,9,[ref]$info,[uint32][Runtime.InteropServices.Marshal]::SizeOf($info))){throw 'Private kill-on-close setup failed.'}
  $entry=Join-Path $PSScriptRoot 'Invoke-TestVmSession.ps1'
  $command='& ''{0}'' -PlanPath ''{1}'' -ApprovedPlanHash ''{2}'' -SessionWorker -ControllerId ''{3}'' -ControlPath ''{4}''' -f $entry.Replace("'","''"),$PlanPath.Replace("'","''"),$PlanHash,$id,$controlPath.Replace("'","''")
  $start=[Diagnostics.ProcessStartInfo]::new();$start.FileName=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe';$start.Arguments='-NoProfile -NonInteractive -EncodedCommand '+[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command));$start.UseShellExecute=$false;$start.CreateNoWindow=$true
  $process=[Diagnostics.Process]::new();$process.StartInfo=$start
  $arm=[Diagnostics.Stopwatch]::GetTimestamp();$overall=([datetime]::Parse($Plan.DeadlineUtc).ToUniversalTime()-[datetime]::UtcNow).TotalSeconds;$last=$arm
  if(-not $process.Start()){throw 'Canonical child launch failed.'}
  if(-not [VilyaTestVmSessionJob]::AssignProcessToJobObject($job,$process.Handle)){throw 'Canonical child private assignment failed.'}
  if((Get-TestVmSessionJobCount $job) -lt 1){throw 'Private assignment not observable.'}
  Write-TestVmSessionJson $controlPath @{ControllerId=$id;PlanHash=$PlanHash;WorkerPid=$process.Id;WorkerStartedUtc=$process.StartTime.ToUniversalTime().ToString('o');SupervisorPid=$PID;SupervisorStartedUtc=(Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o');Assigned=$true;ArmTicks=$arm;Frequency=[Diagnostics.Stopwatch]::Frequency;HostElevationRequests=$ElevationRequests}
  while(-not $process.HasExited){
   if(([Diagnostics.Stopwatch]::GetTimestamp()-$arm)/[Diagnostics.Stopwatch]::Frequency -ge $overall){throw 'Whole-session watchdog expired.'}
   if(Test-Path -LiteralPath (Join-Path $Plan.ArtifactsPath 'phase.json')){$supervisorStage='ReadPhase';$phase=Read-TestVmSessionPhase $Plan $id $process.Id $arm $last;$last=[long]$phase.Ticks}
   elseif(([Diagnostics.Stopwatch]::GetTimestamp()-$arm)/[Diagnostics.Stopwatch]::Frequency -ge 30){throw 'Canonical child did not report its first phase.'}
   $null=$process.WaitForExit(100)
  }
  $supervisorStage='ReadExitedChild'
  $canonical=Read-TestVmSessionExitedChild $Plan $id $process.Id $arm $last $process.ExitCode
  $wait=[Diagnostics.Stopwatch]::StartNew()
  while((Get-TestVmSessionJobCount $job) -ne 0 -and $wait.Elapsed.TotalSeconds -lt 5){Start-Sleep -Milliseconds 50}
  $zero=(Get-TestVmSessionJobCount $job) -eq 0
  if(-not $zero){throw 'Owned descendants remain after canonical exit.'}
 }catch{$leaf=$_.Exception.GetBaseException();$wrapperError=@{Code='FiniteSupervisorFailure';Stage=$supervisorStage;ExceptionClass=$leaf.GetType().Name;HResult=$leaf.HResult;NativeError=$(if($leaf -is [ComponentModel.Win32Exception]){$leaf.NativeErrorCode}else{$leaf.HResult-band65535})}}
 finally{
  if(-not $zero){$null=[VilyaTestVmSessionJob]::TerminateJobObject($job,1);$timer=[Diagnostics.Stopwatch]::StartNew();while((Get-TestVmSessionJobCount $job) -ne 0 -and $timer.Elapsed.TotalSeconds -lt 5){Start-Sleep -Milliseconds 50};$zero=(Get-TestVmSessionJobCount $job) -eq 0}
  $closed=[VilyaTestVmSessionJob]::CloseHandle($job)
  if($process){if(-not $process.HasExited){try{$process.Kill();$null=$process.WaitForExit(1000)}catch{}};$process.Dispose()}
 }
 $success=$canonical -and $canonical.CanonicalReturnSucceeded -and $canonical.VerificationDisposition -in @('Verified','Reconciled') -and -not $wrapperError -and $zero -and $closed
 $result=[pscustomobject]@{ControllerId=$id;Canonical=$canonical;CallerEvidenceError=$wrapperError;JobClosed=$closed;ZeroDescendants=$zero;Success=[bool]$success;HostElevationRequests=$ElevationRequests;HostPromptObserved='NotMeasured';ObservedUtc=[datetime]::UtcNow.ToString('o')}
 Write-TestVmSessionJson (Join-Path $Plan.ArtifactsPath 'session-terminal.json') $result
 $result
}
