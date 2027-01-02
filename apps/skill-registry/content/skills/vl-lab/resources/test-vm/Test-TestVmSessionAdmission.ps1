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
 . "$PSScriptRoot\Test-Fixture.LabSettings.ps1";Use-TestVmFixtureAppData $root;Write-TestVmFixtureSettings -Unchecked
 $payload=Join-Path $root 'payload';New-TestVmSessionDirectory $payload;'fixture'|Set-Content (Join-Path $payload 'build.bin');Protect-TestVmSessionFile (Join-Path $payload 'build.bin')
 foreach($role in @('probe','verifier','scenario')){$text=if($role -eq 'scenario'){'param($PayloadPath,$ResultsPath,$SecretsPath);exit 0'}else{'param($Context);$true'};$path=Join-Path $root "$role.ps1";[IO.File]::WriteAllText($path,$text);Protect-TestVmSessionFile $path}
 $pins=@{};Get-ChildItem $PSScriptRoot -File|Where-Object {$_.Name -like 'TestVm.*.ps1' -or $_.Name -in @('TestVm.Session.Native.cs','Invoke-TestVmSession.ps1','Checkpoint-TestVm.ps1')}|ForEach-Object {$pins[$_.Name]=(Get-FileHash $_.FullName).Hash}
 $plan=@{Version=1;HostId=$env:COMPUTERNAME;VmId=[guid]::NewGuid().ToString();VmName='narya-test-fixture';NamePrefix='narya-test-';BaselineCheckpointId=[guid]::NewGuid().ToString();BaselineCheckpointName='fixture';OwnerRepo='fixture/repo';Issue='402';SessionId='fixture';RunId='fixture';ArtifactsPath=(Join-Path $root 'artifacts');DeadlineUtc=[datetime]::UtcNow.AddHours(1).ToString('o');ExpiresUtc=[datetime]::UtcNow.AddHours(2).ToString('o');PreflightTimeoutSeconds=10;ScenarioTimeoutSeconds=10;OperationTimeoutSeconds=5;BootTimeoutSeconds=10;ReturnTimeoutSeconds=31;ScenarioPhaseTimeoutSeconds=70;AuthorityRef='fixture';ReturnAuthorityRef='fixture';GuestConsentAuthorityRef='fixture';CheckpointName='fixture-run';BuildId='fixture';SourcePins=$pins;PreflightPath=(Join-Path $root 'probe.ps1');PreflightHash=(Get-FileHash (Join-Path $root 'probe.ps1')).Hash;VerifierPath=(Join-Path $root 'verifier.ps1');VerifierHash=(Get-FileHash (Join-Path $root 'verifier.ps1')).Hash;ScenarioPath=(Join-Path $root 'scenario.ps1');ScenarioHash=(Get-FileHash (Join-Path $root 'scenario.ps1')).Hash;PayloadPath=$payload;PayloadFiles=@(@{Path='build.bin';Hash=(Get-FileHash (Join-Path $payload 'build.bin')).Hash})}
 $planPath=Join-Path $root 'plan.json'
 # #410 item 2: the literal NamePrefix is required and checked before host entry.
 $noPrefix=$plan.Clone();$noPrefix.Remove('NamePrefix');Write-TestVmSessionJson $planPath $noPrefix
 $message='';try{Read-TestVmSessionPlan $planPath (Get-FileHash $planPath).Hash|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match 'NamePrefix') "Plan without NamePrefix rejects before host entry; observed '$message'"
 $badPrefix=$plan.Clone();$badPrefix.VmName='narya-lab-fixture';Write-TestVmSessionJson $planPath $badPrefix
 $message='';try{Read-TestVmSessionPlan $planPath (Get-FileHash $planPath).Hash|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match 'prefix') "Wrong frozen literal prefix rejects before host entry; observed '$message'"
 Write-TestVmSessionJson $planPath $plan;$hash=(Get-FileHash $planPath).Hash
 $validated=Read-TestVmSessionPlan $planPath $hash
 Assert ($validated.RunId -eq 'fixture' -and -not(Test-Path $plan.ArtifactsPath)) 'Native frozen admission without session effects'
 # #427: admission refuses a plan artifacts path above the session limit, before any reservation. The limit itself is admitted.
 $sessionLimit=Get-TestVmArtifactsPathLimit Session
 Assert ($root.Length -lt $sessionLimit-1) "The test base folder has $($root.Length) characters; the path-limit cases need fewer than $($sessionLimit-1)."
 $atLimit=Join-Path $root ('p'*($sessionLimit-$root.Length-1))
 $long=$plan.Clone();$long.ArtifactsPath=$atLimit+'p';Write-TestVmSessionJson $planPath $long;$longHash=(Get-FileHash $planPath).Hash
 $message='';try{Read-TestVmSessionPlan $planPath $longHash|Out-Null}catch{$message=$_.Exception.Message}
 Assert ($message -match "^Artifacts path refused: length $($sessionLimit+1) is more than the limit $sessionLimit for a session artifacts path\b" -and $message -notmatch 'ppp') "A plan path of the session limit + 1 is refused at plan read with the length and the limit; observed '$message'"
 # The actual public entry gives the same refusal to the caller and creates nothing.
 $ErrorActionPreference='Continue'
 $refusal=(@(& powershell.exe -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Invoke-TestVmSession.ps1') -PlanPath $planPath -ApprovedPlanHash $longHash -PreflightOnly 2>&1)|Out-String) -replace '\s+',' '
 $ErrorActionPreference='Stop'
 Assert ($LASTEXITCODE -ne 0 -and $refusal -match "Artifacts path refused: length $($sessionLimit+1) " -and -not(Test-Path -LiteralPath $long.ArtifactsPath)) "The public session entry refuses the too-long plan path before any session effect; observed '$refusal'"
 $exact=$plan.Clone();$exact.ArtifactsPath=$atLimit;Write-TestVmSessionJson $planPath $exact
 Assert ((Read-TestVmSessionPlan $planPath (Get-FileHash $planPath).Hash).ArtifactsPath.Length -eq $sessionLimit) 'A plan path of exactly the session limit is admitted'
 # Exercise the actual public native entry. Wrong ABI rejects before inventory, credentials or RunAs.
 'param($Unexpected);throw ''must never execute'''|Set-Content $plan.PreflightPath;$plan.PreflightHash=(Get-FileHash $plan.PreflightPath).Hash;Write-TestVmSessionJson $planPath $plan;$badHash=(Get-FileHash $planPath).Hash
 $ErrorActionPreference='Continue'
 $rejection=@(& powershell.exe -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'Invoke-TestVmSession.ps1') -PlanPath $planPath -ApprovedPlanHash $badHash -PreflightOnly 2>&1)
 $ErrorActionPreference='Stop'
 Assert ($LASTEXITCODE -ne 0 -and -not(Test-Path $plan.ArtifactsPath)) 'Actual preflight ABI rejection before prompt/lease/VM'
 # #500: -PreflightOnly only reads, so an unchecked settings file does not stop it. The session start compares before the reservation.
 'param($Context);$true'|Set-Content $plan.PreflightPath;$plan.PreflightHash=(Get-FileHash $plan.PreflightPath).Hash;Write-TestVmSessionJson $planPath $plan;$goodHash=(Get-FileHash $planPath).Hash
 $entry=Join-Path $PSScriptRoot 'Invoke-TestVmSession.ps1'
 $ErrorActionPreference='Continue'
 # The token is replaced (#414): an Administrator who is not elevated, so this machine's rights and Hyper-V are not read.
 $tokenFake='function Get-FixtureHostToken {[pscustomobject]@{HyperVAdministrator=$false;ElevatedAdministrator=$false;DenyOnlyAdministrator=$true}};Set-Alias Get-TestVmHostToken Get-FixtureHostToken;'
 $preflight=(@(& powershell.exe -NoProfile -NonInteractive -Command ($tokenFake+"& '$($entry.Replace("'","''"))' -PlanPath '$planPath' -ApprovedPlanHash $goodHash -PreflightOnly") 2>&1)|Out-String) -replace '\s+',' '
 $preflightExit=$LASTEXITCODE
 # -ElevatedSupervisor keeps this case from any elevation request if the compare is not there.
 $start=(@(& powershell.exe -NoProfile -NonInteractive -File $entry -PlanPath $planPath -ApprovedPlanHash $goodHash -ElevatedSupervisor 2>&1)|Out-String) -replace '\s+',''
 $ErrorActionPreference='Stop'
 Assert ($preflightExit -eq 0) "-PreflightOnly is not stopped by an unchecked settings file; observed '$preflight'"
 Assert ($LASTEXITCODE -ne 0 -and $start -match 'notthefilethatlastpassedtheslotcheck' -and $start -match 'Test-TestVmLabSlots\.ps1' -and -not(Test-Path -LiteralPath $plan.ArtifactsPath)) "The session start refuses an unchecked settings file before any session effect; observed '$start'"
 # #436: a networked plan for a VM whose slot has no network setting stops at the session start.
 Write-TestVmFixtureSettings
 $net=$plan.Clone();$net.Network=@{request='fixture-link'};$net.ReturnTimeoutSeconds=31;Write-TestVmSessionJson $planPath $net;$netHash=(Get-FileHash $planPath).Hash
 $ErrorActionPreference='Continue'
 $refused=(@(& powershell.exe -NoProfile -NonInteractive -File $entry -PlanPath $planPath -ApprovedPlanHash $netHash -ElevatedSupervisor 2>&1)|Out-String) -replace '\s+',''
 $ErrorActionPreference='Stop'
 Assert ($LASTEXITCODE -ne 0 -and $refused -match 'Networkrequestrefused:theslotofthisVMhasnonetworksetting' -and -not(Test-Path -LiteralPath $plan.ArtifactsPath)) "The session start refuses the network request before any session effect; observed '$refused'"
 # Regression guards for the existing runner prefix guard: they pass on master by design (#410 comment 7880934968).
 # The default prefix refuses a lab target; the exact lab prefix passes to WhatIf.
 $script:prefixInspects=0;$fixtureVm=[guid]::NewGuid();$fixtureBaseline=[guid]::NewGuid()
 function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){$script:prefixInspects++;@{Name='narya-lab-fixture';Id=$fixtureVm;CheckpointId=$fixtureBaseline}}
 $binding=@{VmName='narya-lab-fixture';VmId=$fixtureVm;ScenarioPath=(Join-Path $root 'scenario.ps1');PayloadPath=$payload;CheckpointName='fixture';Credential=[pscredential]::new('fixture',(ConvertTo-SecureString fixture -AsPlainText -Force));ArtifactsPath=(Join-Path $root 'never-created');GuestOnly=$true;ReservationPath='unused';Token='unused';Generation=1;VerifyBaseline={$true};WhatIf=$true}
 $denied=$false;try{Invoke-TestVmRun @binding|Out-Null}catch{$denied=$true};Assert ($denied -and $script:prefixInspects -eq 0) 'Default prefix denies a narya-lab- target before any Inspect'
 Invoke-TestVmRun @binding -NamePrefix 'narya-lab-'|Out-Null
 Assert ($script:prefixInspects -eq 1 -and -not(Test-Path $binding.ArtifactsPath)) 'Exact narya-lab- prefix passes to WhatIf with one Inspect and no artifacts'
 # Simulate the real stale cached phase race at the narrow post-exit read boundary.
 New-TestVmSessionDirectory $plan.ArtifactsPath;$controller='fixture-controller';$arm=[Diagnostics.Stopwatch]::GetTimestamp();$cached='Return'
 Write-TestVmSessionJson (Join-Path $plan.ArtifactsPath 'phase.json') @{ControllerId=$controller;VmId=$plan.VmId;SessionId=$plan.SessionId;RunId=$plan.RunId;Pid=42;Phase='Finished';Sequence=2;Ticks=[Diagnostics.Stopwatch]::GetTimestamp();Frequency=[Diagnostics.Stopwatch]::Frequency;LimitSeconds=10;ObservedUtc=[datetime]::UtcNow.ToString('o')}
 Write-TestVmSessionJson (Join-Path $plan.ArtifactsPath 'canonical-terminal.json') @{ControllerId=$controller;VmId=$plan.VmId;Pid=42;SessionId=$plan.SessionId;RunId=$plan.RunId;CanonicalReturnSucceeded=$true}
 $terminal=Read-TestVmSessionExitedChild ([pscustomobject]$plan) $controller 42 $arm $arm 0
 Assert ($cached -eq 'Return' -and $terminal.CanonicalReturnSucceeded) 'Exited-child path rereads Finished instead of cached Return'
 # Actual generic native JobObject assignment/termination/accounting, harmless sleeping child only.
 Add-Type -Path (Join-Path $PSScriptRoot 'TestVm.Session.Native.cs')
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
 Write-Host 'PASS native admission-before-prompt, fresh final-phase read and actual private Job containment'
}finally{
 if($job -ne [IntPtr]::Zero){$null=[VilyaTestVmSessionJob]::TerminateJobObject($job,1);$null=[VilyaTestVmSessionJob]::CloseHandle($job)}
 if($child){$child.Dispose()}
 $full=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-session-admission-*'){Remove-Item -LiteralPath $full -Recurse -Force}
}
