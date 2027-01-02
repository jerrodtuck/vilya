# Dependency-free, non-Hyper-V regression tests. No guest, host service or remote data changes.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('narya-vm-tests-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $testRoot | Out-Null
$script:stateRoot = Join-Path $testRoot 'state'
function Get-TestVmStateRoot { $script:stateRoot }
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $testRoot
# The entry script compares the settings before it starts a run (#500).
Write-TestVmFixtureSettings
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]1TB}} # #424 gate: fake measurement, ample space
$script:id = [guid]::NewGuid()
$script:snapshot = [guid]::NewGuid()
$script:calls = @()
$script:failAction = ''
$script:restoreCount = 0
$script:exitCode = 0
$script:passed = 0
function Invoke-TestVmOperationLocked($Action, $Context, $TimeoutSeconds) {
    $script:calls += $Action
    $manifest=Join-Path $Context.ArtifactsPath 'run.json'
    if (Test-Path -LiteralPath $manifest) { $script:phaseSnapshots += (Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json).Phase }
    if ($script:failAction -eq 'TimedExecute' -and $Action -eq 'Execute') { throw (New-TestVmFailure 'OperationTimeout') }
    if ($Action -eq 'Restore') { $script:restoreCount++ }
    if ($Action -eq $script:failAction -or ($script:failAction -eq 'Cleanup' -and $Action -eq 'Restore' -and $script:restoreCount -eq 2)) { throw 'Injected operation failure/timeout with SECRET-SENTINEL' }
    if ($Action -eq 'Inspect') { return @{Name='narya-test-windows11';Id=$script:id;CheckpointId=$script:snapshot} }
    if ($Action -eq 'Execute') { return $script:exitCode }
    if ($script:failAction -eq 'Diagnostic' -and $Action -eq 'Export') { return @{Diagnostics='Failed';Detail=@{Substage='Snapshot';ExceptionClass='IOException';ErrorId='PathNotFound'}} }
}
function Assert($Condition, [string]$Message) { if (-not $Condition) { throw "Assertion failed: $Message" } }
function Test-Case([string]$Name, [scriptblock]$Body) {
    $script:calls=@(); $script:phaseSnapshots=@(); $script:failAction=''; $script:restoreCount=0; $script:exitCode=0
    $script:stateRoot = Join-Path $testRoot ([guid]::NewGuid().ToString('N'))
    & $Body
    $script:passed++
    Write-Host "PASS $Name"
}
$scenario = Join-Path $testRoot 'scenario.ps1'
$payload = Join-Path $testRoot 'build.bin'
'exit 0' | Set-Content $scenario
'fixture build' | Set-Content $payload
$script:runParameters = @{ScenarioPath=$scenario;PayloadPath=$payload;CheckpointName='clean-windows';Credential=[pscredential]::new('guest',(ConvertTo-SecureString 'fixture' -AsPlainText -Force));GuestOnly=$true;ResetPolicy='BeforeAndAfter'}
function Run([hashtable]$Extra=@{}) {
    $params = $script:runParameters.Clone()
    $params.ArtifactsPath = Join-Path $testRoot ([guid]::NewGuid().ToString('N'))
    foreach ($key in $Extra.Keys) { $params[$key]=$Extra[$key] }
    if($params.ContainsKey('WhatIf') -and $params.WhatIf){$lease=@{ReservationPath='unused';Token='unused';Generation=1}} elseif(Test-Path -LiteralPath (Get-TestVmLeasePath $script:id)){$v=Read-TestVmLease (Get-TestVmLeasePath $script:id);$lease=@{ReservationPath=(Get-TestVmLeasePath $script:id);Token=$v.token;Generation=$v.generation}} else {
    $lease=New-TestVmReservation -VmId $script:id -BaselineCheckpointId $script:snapshot -OwnerRepo fixture/repo -Issue 402 -Session fixture -Run ([guid]::NewGuid().ToString()) -ExpiresUtc ([datetime]::UtcNow.AddHours(1))
    }
    $params.ReservationPath=$lease.ReservationPath; $params.Token=$lease.Token; $params.Generation=$lease.Generation; $params.VerifyBaseline={param($context) $true}
    $script:lastArtifacts=$params.ArtifactsPath
    Invoke-TestVmRun @params -WarningAction SilentlyContinue
}
try {
    Test-Case 'all scripts parse under Windows PowerShell 5.1' {
        $parseErrors=@()
        Get-ChildItem $PSScriptRoot -Filter *.ps1 -Recurse | ForEach-Object {
            $tokens=$null; $errors=$null
            [Management.Automation.Language.Parser]::ParseFile($_.FullName,[ref]$tokens,[ref]$errors) | Out-Null
            $parseErrors += @($errors)
        }
        Assert ($parseErrors.Count -eq 0) 'PowerShell syntax'
    }
    Test-Case 'success exports before reset and records hashes' {
        $r=Run
        Assert ($r.ExitCode -eq 0 -and $r.Clean -and $r.Files.Count -eq 3) 'successful clean evidence'
        # #410 item 3: the runner owns the actual artifacts folder and its ACL is protected.
        $acl=Get-Acl -LiteralPath $script:lastArtifacts
        Assert ($acl.AreAccessRulesProtected -and $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -eq [Security.Principal.WindowsIdentity]::GetCurrent().User.Value) 'actual artifacts folder protected and runner owned'
        Assert (($script:calls -join ',') -eq 'Inspect,Inspect,Preflight,Restore,Ready,Stage,Execute,Export,Restore,Ready') 'lifecycle ordering'
    }
    Test-Case 'phase is persisted before each operation, including timeout export and restore' {
        $script:failAction='TimedExecute'; $r=Run
        Assert ($r.FailureCode -eq 'OperationTimeout' -and $r.FailureStage -eq 'Scenario') 'timeout classification'
        Assert (($script:phaseSnapshots -join ',') -eq 'IdentityPreflight,CredentialPreflight,ResetBefore,Readiness,Staging,Scenario,Export,ResetAfter,ResetAfter') 'persisted phase precedes operation'
        Assert (($r.StageHistory | Where-Object {$_.Phase -eq 'Scenario'}).TimeoutSeconds -eq 1800) 'persisted scenario deadline'
        Assert ($r.Phase -eq 'Finished' -and $r.StageHistory[-3].Phase -eq 'Export' -and $r.StageHistory[-2].Phase -eq 'ResetAfter') 'final history retains teardown ordering'
    }
    Test-Case 'progress persistence failure still exports and restores but never reports clean success' {
        $originalJournal=(Get-Command Write-TestVmJournal).ScriptBlock
        function Write-TestVmJournal($Path,$Value) {
            if ($Value.Contains('Phase') -and $Value.Phase -eq 'Export') { throw 'Injected evidence failure' }
            & $originalJournal $Path $Value
        }
        $r=Run
        Assert ($r.ExitCode -ne 0 -and -not $r.Clean -and $r.ProgressWriteFailed -and $r.FailureCode -eq 'EvidenceWriteFailed') 'failed evidence cannot be green'
        Assert ($r.Export -eq 'Succeeded' -and $r.Cleanup -eq 'Restored') 'evidence failure does not skip teardown'
    }
    Test-Case 'guest exit status propagated after export and cleanup' {
        $script:exitCode=37; $r=Run
        Assert ($r.ExitCode -eq 37 -and $r.TestExitCode -eq 37 -and $r.Cleanup -eq 'Restored') 'guest failure status'
    }
    Test-Case 'missing guest exit cannot be green' {
        $script:exitCode=$null; $r=Run
        Assert ($r.ExitCode -ne 0 -and $r.Cleanup -eq 'Restored') 'missing exit status'
    }
    Test-Case 'execution timeout still exports and restores' {
        $script:failAction='Execute'; $r=Run
        Assert ($r.ExitCode -ne 0 -and $r.Export -eq 'Succeeded' -and $r.Cleanup -eq 'Restored') 'failure finally path'
    }
    Test-Case 'boot timeout still exports and restores' {
        $script:failAction='Ready'; $r=Run
        Assert ($r.ExitCode -ne 0 -and $script:restoreCount -eq 2) 'bounded readiness failure path'
    }
    Test-Case 'staging failure still exports and restores' {
        $script:failAction='Stage'; $r=Run
        Assert ($r.ExitCode -ne 0 -and $script:restoreCount -eq 2) 'stage failure cleanup'
    }
    Test-Case 'credential preflight failure never resets' {
        $script:failAction='Preflight'; $r=Run
        Assert ($r.ExitCode -ne 0 -and $script:restoreCount -eq 0 -and $script:calls -notcontains 'Execute') 'credential safety'
    }
    Test-Case 'missing baseline fails before mutation' {
        $script:failAction='Inspect'; $threw=$false
        try { Run } catch { $threw=$true }
        Assert ($threw -and ($script:calls -join ',') -eq 'Inspect') 'missing baseline'
    }
    Test-Case 'WhatIf leaves no output, journal or lock root' {
        $out=Join-Path $testRoot 'whatif'; Run @{WhatIf=$true;ArtifactsPath=$out}
        Assert (-not (Test-Path $out) -and -not (Test-Path $script:stateRoot) -and $script:restoreCount -eq 0) 'dry-run mutations'
    }
    Test-Case 'too-long artifacts path is refused before Inspect and makes no folder or journal (#427)' {
        $limit=Get-TestVmArtifactsPathLimit Context
        Assert ($testRoot.Length -lt $limit-1) "The test base folder has $($testRoot.Length) characters; the path-limit case needs fewer than $($limit-1)."
        $out=Join-Path $testRoot ('p'*($limit-$testRoot.Length))
        $message=''; try { Run @{ArtifactsPath=$out} | Out-Null } catch { $message=$_.Exception.Message }
        Assert ($message -match "^Artifacts path refused: length $($limit+1) is more than the limit $limit for a context artifacts path\b" -and $message -notmatch 'ppp') "path refusal with the length and the limit; observed '$message'"
        Assert ($script:calls.Count -eq 0 -and -not (Test-Path -LiteralPath $out) -and -not (Test-Path -LiteralPath (Join-Path $script:stateRoot "$script:id.json")) -and (Read-TestVmLease (Get-TestVmLeasePath $script:id)).state -eq 'Reserved') 'no Inspect, folder, journal or lease change'
        # The actual entry script suppresses raw exception text. It gives this secret-free refusal to the caller.
        $command="& '$(Join-Path $PSScriptRoot 'Invoke-TestVm.ps1')' -ScenarioPath '$scenario' -PayloadPath '$payload' -CheckpointName fixture -ArtifactsPath '$out' -ReservationPath unused -Token unused -Generation 1 -VerifyBaseline {`$true} -GuestOnly"
        # The token is replaced (#414), so the case does not depend on the rights of this machine.
        $command='function Get-FixtureHostToken {[pscustomobject]@{HyperVAdministrator=$true;ElevatedAdministrator=$false;DenyOnlyAdministrator=$false}};Set-Alias Get-TestVmHostToken Get-FixtureHostToken;'+$command
        $ErrorActionPreference='Continue'
        $entryOutput=(@(& powershell.exe -NoProfile -NonInteractive -Command $command 2>&1) | Out-String) -replace '\s+',' '
        $ErrorActionPreference='Stop'
        Assert ($LASTEXITCODE -eq 1 -and $entryOutput -match "Artifacts path refused: length $($limit+1) is more than the limit $limit ") "entry script gives the path refusal; observed '$entryOutput'"
    }
    Test-Case 'the entry script gives the network refusal to the caller (#436)' {
        # The fake job answers Inspect, so the actual entry runs with no Hyper-V call. The fixture slot has no network.
        $fake="function Get-FixtureHostToken {[pscustomobject]@{HyperVAdministrator=`$true;ElevatedAdministrator=`$false;DenyOnlyAdministrator=`$false}};Set-Alias Get-TestVmHostToken Get-FixtureHostToken;function Start-Job {param([object[]]`$ArgumentList,`$ScriptBlock) [pscustomobject]@{State='Completed';Output=@(@{Name='narya-test-windows11';Id=[guid]'$script:id';CheckpointId=[guid]'$script:snapshot'})}};function Wait-Job {param(`$Job,`$Timeout) `$Job};function Receive-Job {param(`$Job,`$ErrorAction) `$Job.Output};function Remove-Job {param(`$Job,[switch]`$Force,`$ErrorAction)};"
        $command=$fake+"& '$(Join-Path $PSScriptRoot 'Invoke-TestVm.ps1')' -ScenarioPath '$scenario' -PayloadPath '$payload' -CheckpointName fixture -VmId '$script:id' -Credential ([pscredential]::new('guest',(ConvertTo-SecureString 'fixture' -AsPlainText -Force))) -ArtifactsPath '$(Join-Path $testRoot 'netentry')' -ReservationPath unused -Token unused -Generation 1 -VerifyBaseline {`$true} -GuestOnly -NetworkRequest fixture-link"
        $ErrorActionPreference='Continue'
        $entryOutput=(@(& powershell.exe -NoProfile -NonInteractive -Command $command 2>&1) | Out-String) -replace '\s+',''
        $ErrorActionPreference='Stop'
        Assert ($LASTEXITCODE -eq 1 -and $entryOutput -match 'Networkrequestrefused:theslotofthisVMhasnonetworksetting') "entry script gives the network refusal; observed '$entryOutput'"
    }
    Test-Case 'export failure cannot be green or clean' {
        $script:failAction='Export'; $r=Run
        Assert ($r.ExitCode -ne 0 -and -not $r.Clean -and $r.Cleanup -eq 'RetainedDirty') 'export failure'
    }
    Test-Case 'cleanup failure cannot be green or clean' {
        $script:failAction='Cleanup'; $r=Run
        Assert ($r.ExitCode -ne 0 -and -not $r.Clean -and $r.Cleanup -eq 'Failed') 'cleanup failure'
    }
    Test-Case 'Before leaves journal dirty after success' {
        $r=Run @{ResetPolicy='Before'}
        Assert ($r.ExitCode -eq 0 -and -not $r.Clean -and $script:restoreCount -eq 1) 'before policy'
        $r2=Run @{ResetPolicy='Never'}
        Assert ($r2.ExitCode -ne 0 -and $script:restoreCount -eq 1) 'Never dirty rejection'
    }
    Test-Case 'Never refuses absent journal' {
        $r=Run @{ResetPolicy='Never'}
        Assert ($r.ExitCode -ne 0 -and $script:calls -notcontains 'Execute') 'unknown-state rejection'
    }
    Test-Case 'Never accepts clean journal but marks reuse dirty' {
        Run | Out-Null
        $script:calls=@(); $script:restoreCount=0
        $r=Run @{ResetPolicy='Never'}
        Assert ($r.ExitCode -eq 0 -and -not $r.Clean -and $script:restoreCount -eq 0) 'never policy'
    }
    Test-Case 'interrupted marker and changed baseline refuse Never' {
        New-Item -ItemType Directory $script:stateRoot | Out-Null
        Write-TestVmJournal (Join-Path $script:stateRoot "$script:id.json") @{State='Dirty';CheckpointId=[string]$script:snapshot}
        $denied=$false;try{Run @{ResetPolicy='Never'}|Out-Null}catch{$denied=$true};Assert $denied 'interrupted marker'
        Write-TestVmJournal (Join-Path $script:stateRoot "$script:id.json") @{State='Clean';CheckpointId=[string][guid]::NewGuid()}
        $r=Run @{ResetPolicy='Never'}; Assert ($r.ExitCode -ne 0) 'changed baseline'
    }
    Test-Case 'KeepOnFailure retains only failed runs' {
        $script:exitCode=9; $r=Run @{KeepOnFailure=$true}
        Assert ($r.ExitCode -eq 9 -and $script:restoreCount -eq 1 -and -not $r.Clean) 'retained failure'
        $script:restoreCount=0; $script:exitCode=0; $r=Run @{KeepOnFailure=$true}
        Assert ($r.ExitCode -eq 0 -and $script:restoreCount -eq 2 -and $r.Clean) 'successful cleanup despite keep switch'
    }
    Test-Case 'literal identity/prefix and VM ID mismatch rejected' {
        foreach ($extra in @(@{VmName='narya-test-*'},@{NamePrefix=''},@{VmName='cygnet_dev'},@{VmId=[guid]::NewGuid()})) {
            $threw=$false; try { Run $extra } catch { $threw=$true }; Assert $threw 'identity guard'
        }
        Assert ($script:restoreCount -eq 0) 'identity no reset'
    }
    Test-Case 'plaintext scenario secrets refused' {
        $threw=$false; try { Run @{Secrets=@{OpenAI='secret'}} } catch { $threw=$true }
        Assert $threw 'secure inputs only'
    }
    Test-Case 'cross-process lock contention and release' {
        $lock=Enter-TestVmLock $script:id
        try {
            $job=Start-Job -ArgumentList "$PSScriptRoot\TestVm.Runner.ps1",$script:id -ScriptBlock {
                param($path,$id); . $path
                try { $m=Enter-TestVmLock $id; $m.ReleaseMutex();$m.Dispose(); 'acquired' } catch { 'busy' }
            }
            $job | Wait-Job -Timeout 15 | Out-Null
            $answer=Receive-Job $job; Remove-Job $job -Force
            Assert ($answer -eq 'busy') 'cross-process contention'
        } finally { $lock.ReleaseMutex();$lock.Dispose() }
        $lock=Enter-TestVmLock $script:id; $lock.ReleaseMutex();$lock.Dispose()
    }
    Test-Case 'exception payload is absent from evidence' {
        $script:failAction='Execute'; $r=Run
        Assert (($r | ConvertTo-Json -Depth 8) -notmatch 'SECRET-SENTINEL') 'exception suppression'
    }
    Test-Case 'diagnostic failure preserves export and restore but fails the run' {
        $script:failAction='Diagnostic'; $r=Run
        Assert ($r.Export -eq 'Succeeded' -and $r.Cleanup -eq 'Restored' -and $r.Diagnostics -eq 'Failed' -and $r.ExitCode -ne 0) 'diagnostic failure'
        Assert ($r.DiagnosticsDetail.Substage -eq 'Snapshot') 'separate diagnostic detail'
    }
    . "$PSScriptRoot\TestVm.Transport.ps1"
    Test-Case 'real transport job timeout is bounded and sanitized' {
        $timer=[Diagnostics.Stopwatch]::StartNew()
        $job=Start-Job { Start-Sleep -Seconds 30; 'unexpected' }
        $threw=$false; $code=''
        try { Receive-TestVmBoundedJob $job 1 'TestTimeout' } catch { $threw=$true; $code=Get-TestVmFailureCode $_.Exception }
        Assert ($code -eq 'OperationTimeout') 'host timeout code'
        Assert ($threw -and $timer.Elapsed.TotalSeconds -lt 15) 'real bounded job timeout'
    }
    Test-Case 'real failed transport job suppresses payload' {
        $job=Start-Job { throw 'SECRET-SENTINEL' }
        $message=''; try { Receive-TestVmBoundedJob $job 10 'TestFailure' } catch { $message=$_.Exception.Message }
        Assert ($message -eq 'TestVm:JobFailed' -and $message -notmatch 'SECRET-SENTINEL') 'job failure secrecy'
    }
    Test-Case 'remote failure envelope remains distinct from timeout and job failure' {
        $job=Start-Job { [pscustomobject]@{TestVmFailure='RemotingFailed'} }
        $code=''; try { Receive-TestVmBoundedJob $job 10 'RemoteFailure' } catch { $code=Get-TestVmFailureCode $_.Exception }
        Assert ($code -eq 'RemotingFailed') 'remoting classification'
    }
    Write-Host "$script:passed generic runner cases passed"
} finally {
    # Remove only this test-created, resolved temp directory.
    $resolved=[IO.Path]::GetFullPath($testRoot)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if ($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'narya-vm-tests-*') { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
