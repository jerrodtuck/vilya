# Native admission and finite JobObject proof. No VM, credential, lease or elevation calls.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.SessionPlan.ps1"
. "$PSScriptRoot\TestVm.SessionIO.ps1"
. "$PSScriptRoot\TestVm.SessionSupervisor.ps1"
function Assert($value,$message){if(-not $value){throw $message}}
$root=Join-Path $env:TEMP ('vilya-session-admission-'+[guid]::NewGuid().ToString('N'));New-TestVmSessionDirectory $root
$job=[IntPtr]::Zero;$child=$null
try{
 $payload=Join-Path $root 'payload';New-TestVmSessionDirectory $payload;'fixture'|Set-Content (Join-Path $payload 'build.bin');Protect-TestVmSessionFile (Join-Path $payload 'build.bin')
 foreach($role in @('probe','verifier','scenario')){$text=if($role -eq 'scenario'){'param($PayloadPath,$ResultsPath,$SecretsPath);exit 0'}else{'param($Context);$true'};$path=Join-Path $root "$role.ps1";[IO.File]::WriteAllText($path,$text);Protect-TestVmSessionFile $path}
 $pins=@{};Get-ChildItem $PSScriptRoot -File|Where-Object {$_.Name -like 'TestVm.*.ps1' -or $_.Name -in @('TestVm.Session.Native.cs','Invoke-TestVmSession.ps1','Checkpoint-TestVm.ps1')}|ForEach-Object {$pins[$_.Name]=(Get-FileHash $_.FullName).Hash}
 $plan=@{Version=1;HostId=$env:COMPUTERNAME;VmId=[guid]::NewGuid().ToString();VmName='narya-test-fixture';NamePrefix='narya-test-';BaselineCheckpointId=[guid]::NewGuid().ToString();BaselineCheckpointName='fixture';OwnerRepo='fixture/repo';Issue='402';SessionId='fixture';RunId='fixture';ArtifactsPath=(Join-Path $root 'artifacts');DeadlineUtc=[datetime]::UtcNow.AddHours(1).ToString('o');ExpiresUtc=[datetime]::UtcNow.AddHours(2).ToString('o');PreflightTimeoutSeconds=10;ScenarioTimeoutSeconds=10;OperationTimeoutSeconds=5;BootTimeoutSeconds=10;ReturnTimeoutSeconds=30;ScenarioPhaseTimeoutSeconds=70;AuthorityRef='fixture';ReturnAuthorityRef='fixture';GuestConsentAuthorityRef='fixture';CheckpointName='fixture-run';BuildId='fixture';SourcePins=$pins;PreflightPath=(Join-Path $root 'probe.ps1');PreflightHash=(Get-FileHash (Join-Path $root 'probe.ps1')).Hash;VerifierPath=(Join-Path $root 'verifier.ps1');VerifierHash=(Get-FileHash (Join-Path $root 'verifier.ps1')).Hash;ScenarioPath=(Join-Path $root 'scenario.ps1');ScenarioHash=(Get-FileHash (Join-Path $root 'scenario.ps1')).Hash;PayloadPath=$payload;PayloadFiles=@(@{Path='build.bin';Hash=(Get-FileHash (Join-Path $payload 'build.bin')).Hash})}
 $planPath=Join-Path $root 'plan.json';Write-TestVmSessionJson $planPath $plan;$hash=(Get-FileHash $planPath).Hash
 $badPrefix=$plan.Clone();$badPrefix.VmName='narya-lab-fixture';Write-TestVmSessionJson $planPath $badPrefix
 $denied=$false;try{Read-TestVmSessionPlan $planPath (Get-FileHash $planPath).Hash|Out-Null}catch{$denied=$true};Assert $denied 'Wrong frozen literal prefix rejects before host entry'
 Write-TestVmSessionJson $planPath $plan;$hash=(Get-FileHash $planPath).Hash
 $validated=Read-TestVmSessionPlan $planPath $hash
 Assert ($validated.RunId -eq 'fixture' -and -not(Test-Path $plan.ArtifactsPath)) 'Native frozen admission without session effects'
 # Exercise the actual public native entry. Wrong ABI rejects before inventory, credentials or RunAs.
 'param($Unexpected);throw ''must never execute'''|Set-Content $plan.PreflightPath;$plan.PreflightHash=(Get-FileHash $plan.PreflightPath).Hash;Write-TestVmSessionJson $planPath $plan;$badHash=(Get-FileHash $planPath).Hash
 $ErrorActionPreference='Continue'
 $rejection=@(& powershell.exe -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Invoke-TestVmSession.ps1') -PlanPath $planPath -ApprovedPlanHash $badHash -PreflightOnly 2>&1)
 $ErrorActionPreference='Stop'
 Assert ($LASTEXITCODE -ne 0 -and -not(Test-Path $plan.ArtifactsPath)) 'Actual preflight ABI rejection before prompt/lease/VM'
 $script:prefixInspects=0;$fixtureVm=[guid]::NewGuid();$fixtureBaseline=[guid]::NewGuid()
 function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){$script:prefixInspects++;@{Name='narya-lab-fixture';Id=$fixtureVm;CheckpointId=$fixtureBaseline}}
 $binding=@{VmName='narya-lab-fixture';VmId=$fixtureVm;ScenarioPath=(Join-Path $root 'scenario.ps1');PayloadPath=$payload;CheckpointName='fixture';Credential=[pscredential]::new('fixture',(ConvertTo-SecureString fixture -AsPlainText -Force));ArtifactsPath=(Join-Path $root 'never-created');GuestOnly=$true;ReservationPath='unused';Token='unused';Generation=1;VerifyBaseline={$true};WhatIf=$true}
 $denied=$false;try{Invoke-TestVmRun @binding|Out-Null}catch{$denied=$true};Assert ($denied -and $script:prefixInspects -eq 0) 'Native default wrong-prefix denial precedes any Inspect'
 Invoke-TestVmRun @binding -NamePrefix 'narya-lab-'|Out-Null
 Assert ($script:prefixInspects -eq 1 -and -not(Test-Path $binding.ArtifactsPath)) 'Exact native prefix binding passes to WhatIf without reservation'
 # Simulate the real stale cached phase race at the narrow post-exit read boundary.
 New-TestVmSessionDirectory $plan.ArtifactsPath;$controller='fixture-controller';$arm=[Diagnostics.Stopwatch]::GetTimestamp();$cached='Return'
 Write-TestVmSessionJson (Join-Path $plan.ArtifactsPath 'phase.json') @{ControllerId=$controller;VmId=$plan.VmId;SessionId=$plan.SessionId;RunId=$plan.RunId;Pid=42;Phase='Finished';Sequence=2;Ticks=[Diagnostics.Stopwatch]::GetTimestamp();Frequency=[Diagnostics.Stopwatch]::Frequency;LimitSeconds=10;ObservedUtc=[datetime]::UtcNow.ToString('o')}
 Write-TestVmSessionJson (Join-Path $plan.ArtifactsPath 'canonical-terminal.json') @{ControllerId=$controller;VmId=$plan.VmId;Pid=42;SessionId=$plan.SessionId;RunId=$plan.RunId;CanonicalReturnSucceeded=$true}
 $terminal=Read-TestVmSessionExitedChild ([pscustomobject]$plan) $controller 42 $arm $arm 0
 Assert ($cached -eq 'Return' -and $terminal.CanonicalReturnSucceeded) 'Exited-child path rereads Finished instead of cached Return'
 # Actual generic native JobObject assignment/termination/accounting, harmless sleeping child only.
 if(-not ('VilyaTestVmSessionJob' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TestVm.Session.Native.cs')}
 $job=[VilyaTestVmSessionJob]::CreateJobObject([IntPtr]::Zero,$null);Assert ($job -ne [IntPtr]::Zero) 'Native Job create'
 $info=New-Object 'VilyaTestVmSessionJob+EXTENDED';$basic=New-Object 'VilyaTestVmSessionJob+BASIC';$basic.LimitFlags=0x2000;$info.BasicLimitInformation=$basic
 Assert ([VilyaTestVmSessionJob]::SetInformationJobObject($job,9,[ref]$info,[uint32][Runtime.InteropServices.Marshal]::SizeOf($info))) 'Kill-on-close native containment'
 $start=[Diagnostics.ProcessStartInfo]::new();$start.FileName=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe';$start.Arguments='-NoProfile -NonInteractive -Command Start-Sleep -Seconds 30';$start.UseShellExecute=$false;$start.CreateNoWindow=$true
 $child=[Diagnostics.Process]::new();$child.StartInfo=$start;$null=$child.Start()
 Assert ([VilyaTestVmSessionJob]::AssignProcessToJobObject($job,$child.Handle)) 'Native exact child assignment'
 Assert ((Get-TestVmSessionJobCount $job) -ge 1) 'Native assigned process observed'
 Assert ([VilyaTestVmSessionJob]::TerminateJobObject($job,1)) 'Terminate only owned Job'
 Assert ($child.WaitForExit(5000)) 'Owned child terminated boundedly'
 Assert ((Get-TestVmSessionJobCount $job) -eq 0) 'Native zero descendants'
 $racePath=Join-Path $root 'race.json';Write-TestVmSessionJson $racePath @{Sequence=0;Padding=('x'*100000)}
 $io=Join-Path $PSScriptRoot 'TestVm.SessionIO.ps1'
 $reader=Start-Job -ArgumentList $racePath,$io -ScriptBlock {param($p,$io);. $io;for($i=0;$i -lt 100;$i++){$v=Read-TestVmSessionJson $p;if($null -eq $v.Sequence){throw 'Partial receipt accepted'}}}
 try{for($i=1;$i -le 100;$i++){Write-TestVmSessionJson $racePath @{Sequence=$i;Padding=('x'*100000)}};$null=Wait-Job $reader -Timeout 20;$null=Receive-Job $reader -ErrorAction Stop;Assert ($reader.State -eq 'Completed') 'Concurrent native delete-sharing reader/atomic replacement completes'}finally{Remove-Job $reader -Force}
 $held=[IO.File]::Open(($racePath+'.lck'),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
 $clock=[Diagnostics.Stopwatch]::StartNew();$bounded=$false
 try{try{Read-TestVmSessionJson $racePath -LockTimeoutMilliseconds 50|Out-Null}catch{$bounded=$_.Exception.GetBaseException() -is [TimeoutException]}}finally{$held.Dispose()}
 Assert ($bounded -and $clock.Elapsed.TotalMilliseconds -lt 500 -and (Test-Path ($racePath+'.lck'))) 'Expected lock contention is bounded and stable sidecar retained'
 $denyPath=Join-Path $root 'denied.json';Write-TestVmSessionJson $denyPath @{Fixture=$true}
 $lockPath=$denyPath+'.lck';$originalAcl=Get-Acl $lockPath;$deniedAcl=Get-Acl $lockPath
 $deniedAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.WindowsIdentity]::GetCurrent().User,'WriteData','Deny'))
 [IO.File]::SetAccessControl($lockPath,$deniedAcl);$clock=[Diagnostics.Stopwatch]::StartNew();$deniedCode=0
 try{try{Read-TestVmSessionJson $denyPath|Out-Null}catch{$deniedCode=$_.Exception.GetBaseException().HResult-band65535}}finally{[IO.File]::SetAccessControl($lockPath,$originalAcl)}
 Assert ($deniedCode -eq 5 -and $clock.Elapsed.TotalMilliseconds -lt 500) 'Actual access denial fails immediately without retry broadening'
 Write-Host 'PASS native admission-before-prompt, fresh final-phase read and actual private Job containment'
}finally{
 if($job -ne [IntPtr]::Zero){$null=[VilyaTestVmSessionJob]::TerminateJobObject($job,1);$null=[VilyaTestVmSessionJob]::CloseHandle($job)}
 if($child){$child.Dispose()}
 $full=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-session-admission-*'){Remove-Item -LiteralPath $full -Recurse -Force}
}
