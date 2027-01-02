# Lifecycle policy, host reservation and evidence. The Hyper-V boundary lives in TestVm.Transport.ps1.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\TestVm.Progress.ps1"
. "$PSScriptRoot\TestVm.SessionIO.ps1"
. "$PSScriptRoot\TestVm.ArtifactsPath.ps1"
. "$PSScriptRoot\TestVm.Lease.ps1"
. "$PSScriptRoot\TestVm.FreeSpace.ps1"
. "$PSScriptRoot\TestVm.LabSettings.ps1"
. "$PSScriptRoot\TestVm.RunCheckpoint.ps1"
. "$PSScriptRoot\TestVm.Network.ps1"
. "$PSScriptRoot\TestVm.Recovery.ps1"
. "$PSScriptRoot\TestVm.PreStaging.ps1"
. "$PSScriptRoot\TestVm.OffRecovery.ps1"
. "$PSScriptRoot\TestVm.RetainedExport.ps1"
. "$PSScriptRoot\TestVm.Credential.ps1"

function Get-TestVmStateRoot { Join-Path $env:ProgramData 'NaryaTestVm' }

# The VM lock. A second account of Hyper-V Administrators gets "in use", not "access denied" (#441).
# The list applies when this call creates the lock; an existing lock keeps the list of its creator.
function New-TestVmMutex([guid]$VmId) {
    $security = [Security.AccessControl.MutexSecurity]::new()
    $full = @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value, 'S-1-5-18', 'S-1-5-32-544')
    foreach ($sid in $full + $script:TestVmHyperVAdministrators) {
        $rights = if ($sid -eq $script:TestVmHyperVAdministrators) { 'Modify,Synchronize' } else { 'FullControl' }
        $security.AddAccessRule([Security.AccessControl.MutexAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid), $rights, 'Allow'))
    }
    $created = $false
    [Threading.Mutex]::new($false, "Global\NaryaTestVm-$VmId", [ref]$created, $security)
}

function Enter-TestVmLock([guid]$VmId) {
    $mutex = New-TestVmMutex $VmId
    try {
        try { $owned = $mutex.WaitOne(0) }
        catch [Threading.AbandonedMutexException] { $mutex.ReleaseMutex(); throw 'Abandoned mutex requires reconciliation.' }
        if (-not $owned) { throw 'VM is reserved by another process (possibly another repository).' }
        return $mutex
    } catch { $mutex.Dispose(); throw }
}

function Write-TestVmJournal($Path, $Value) {
    $temp = "$Path.tmp"
    $Value | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $temp -Encoding UTF8
    Move-Item -LiteralPath $temp -Destination $Path -Force
}

# vilya-size-exception: one ordered try/finally that holds the VM mutex, the evidence and the lease result.
# A split is a restructure of the run lifecycle and not part of a feature change; #436 moved its network stage out.
function Invoke-TestVmRun {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$ScenarioPath,
        [Parameter(Mandatory)][string]$PayloadPath,
        [Parameter(Mandatory)][string]$CheckpointName,
        [string]$VmName = 'narya-test-windows11',
        [guid]$VmId = [guid]::Empty,
        [string]$NamePrefix = 'narya-test-',
        [ValidateSet('BeforeAndAfter','Before','Never')][string]$ResetPolicy = 'Before',
        [switch]$KeepOnFailure,
        [string]$ContinuationScenarioPath,
        [string]$CredentialPath,
    [pscredential]$Credential,
        [hashtable]$Secrets = @{},
        [Parameter(Mandatory)][string]$ArtifactsPath,
        [string]$BuildId = 'unspecified',
        [ValidateRange(1,86400)][int]$BootTimeoutSeconds = 180,
        [ValidateRange(1,86400)][int]$ScenarioTimeoutSeconds = 1800,
        [ValidateRange(1,86400)][int]$OperationTimeoutSeconds = 300,
        [Parameter(Mandatory)][string]$ReservationPath,
        [Parameter(Mandatory)][string]$Token,
        [Parameter(Mandatory)][long]$Generation,
        [Parameter(Mandatory)][scriptblock]$VerifyBaseline,
        [Parameter(Mandatory)][switch]$GuestOnly,
        # The link of the operator ask. Only a run with a request uses the network (#436).
        [string]$NetworkRequest
    )
    if (-not $GuestOnly) { throw 'Only reviewed scenarios with no host/remote data mutations are allowed.' }

    Assert-TestVmNameAllowed $VmName $NamePrefix
    # A too-long artifacts path is refused before Inspect, the lock and the new folder (#427).
    Assert-TestVmArtifactsPath $ArtifactsPath Context
    foreach ($p in @($ScenarioPath, $PayloadPath)) {
        if (-not (Test-Path -LiteralPath $p)) { throw 'Scenario or payload path does not exist.' }
    }
    $scenario = Get-Item -LiteralPath $ScenarioPath
    if ($scenario.PSIsContainer -or $scenario.Extension -ne '.ps1') { throw 'Scenario must be a PowerShell script.' }
    $payload = Get-Item -LiteralPath $PayloadPath
    $guestTools=Get-Item -LiteralPath (Join-Path $PSScriptRoot 'TestVm.Guest.ps1')
    $files = @($scenario,$guestTools) + @(if ($payload.PSIsContainer) { Get-ChildItem -LiteralPath $payload.FullName -Recurse -File -Force } else { $payload })
    $items = @($scenario, $payload) + @(if ($payload.PSIsContainer) { Get-ChildItem -LiteralPath $payload.FullName -Recurse -Force })
    if (@($items | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count) { throw 'Reparse points are not accepted in scenario/payload.' }
    if (-not $Credential) {
        if ($VmId -eq [guid]::Empty) { throw 'Exact VM ID required for unattended credential binding.' }
        if (-not $CredentialPath) { $CredentialPath=Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$VmId.bin" }
        $Credential=Get-TestVmCredentialFile $CredentialPath 'lab-admin' $VmId
    }
    if (-not $Credential -or $Credential.Password.Length -eq 0) { throw 'Provide an authorized PSCredential from Get-Credential or a secure vault.' }
    foreach ($value in $Secrets.Values) { if ($value -isnot [securestring]) { throw 'Scenario secrets must be SecureString values.' } }
    $output = [IO.Path]::GetFullPath($ArtifactsPath)
    if (Test-Path -LiteralPath $output) { throw 'ArtifactsPath must be a new per-run directory.' }
    if ($output.StartsWith($payload.FullName.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Artifacts must be outside payload.' }
    $context = @{ VmName=$VmName; VmId=$VmId; CheckpointName=$CheckpointName; Credential=$Credential
        GuestToolsPath=$guestTools.FullName; ScenarioPath=$scenario.FullName; PayloadPath=$payload.FullName; ArtifactsPath=$output; Secrets=$Secrets
        ReservationPath=$ReservationPath; Token=$Token; Generation=$Generation
        GuestRoot=('C:\ProgramData\NaryaTestRuns\' + [guid]::NewGuid().ToString('N')) }
    # Read-only identity/tooling/checkpoint inspection; duplicate checkpoint names fail closed.
    $identity = Invoke-TestVmOperationLocked 'Inspect' $context $OperationTimeoutSeconds
    if ($identity.Name -cne $VmName -or ($VmId -ne [guid]::Empty -and $identity.Id -ne $VmId)) { throw 'Exact VM identity mismatch.' }
    $context.VmId = [guid]$identity.Id
    $context.CheckpointId = [guid]$identity.CheckpointId
    # A request that the slot cannot serve is refused here, before the lock and each change.
    $network=$null
    if($PSBoundParameters.ContainsKey('NetworkRequest')){Assert-TestVmNetworkRequest $NetworkRequest;$network=Get-TestVmRunNetwork $context.VmId}
    if (-not $PSCmdlet.ShouldProcess("$VmName/$($context.VmId)/$CheckpointName", "Run scenario; reset policy $ResetPolicy")) { return }
    $lock = Enter-TestVmLock $context.VmId
    $statePath = $null
    $started = $false
    $exported = $false
    $evidence = [ordered]@{ RunId=($context.GuestRoot | Split-Path -Leaf); StartedUtc=[DateTime]::UtcNow.ToString('o')
        VmName=$VmName; VmId=$context.VmId; Checkpoint=$CheckpointName; CheckpointId=$context.CheckpointId
        BuildId=$BuildId; Files=@(); Scenario=$scenario.Name; GuestRoot=$context.GuestRoot; ResetPolicy=$ResetPolicy; KeepOnFailure=[bool]$KeepOnFailure
        TestExitCode=$null; ExitCode=1; Export='NotAttempted'; Cleanup='NotAttempted'; Clean=$false; FailureStage=$null; FailureCode=$null; FailureDetail=$null; Diagnostics='NotAttempted'; DiagnosticsDetail=$null; ExportFailureDetail=$null; ExportFailureCode=$null; CleanupFailureCode=$null; Phase='Preflight'; UpdatedUtc=$null; PhaseDeadlineUtc=$null; PhaseTimeoutSeconds=0; Timeouts=@{Boot=$BootTimeoutSeconds;Scenario=$ScenarioTimeoutSeconds;Operation=$OperationTimeoutSeconds}; StageHistory=@(); ProgressWriteFailed=$false; Events=@() }
    if($network){$evidence.Network=[ordered]@{Request=$NetworkRequest;SwitchName=$network.SwitchName;Probe=@();DisconnectFailed=$false}}
    $phase = 'JournalAndPaths'
    try {
        $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
        $root = Get-TestVmStateRoot
        New-Item -ItemType Directory -Path $root -Force | Out-Null
        $statePath = Join-Path $root "$($context.VmId).json"
        if ($ResetPolicy -eq 'Never') {
            if (-not (Test-Path -LiteralPath $statePath)) { throw 'Never requires a known clean journal from a completed reset run.' }
            $prior = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
            if ($prior.State -ne 'Clean' -or $prior.CheckpointId -ne [string]$context.CheckpointId) { throw 'Never refused: interrupted/dirty run or different baseline. Use a reset policy.' }
        }
        New-TestVmSessionDirectory $output
        $evidence.Files = @($files | ForEach-Object {
            $relative = if ($_.FullName -eq $scenario.FullName) { 'scenario.ps1' }
                elseif ($_.FullName -eq $guestTools.FullName) { 'guest-tools.ps1' }
                elseif ($payload.PSIsContainer) { 'payload\' + $_.FullName.Substring($payload.FullName.TrimEnd('\').Length + 1) }
                else { 'payload\' + $_.Name }
            @{ Name=$_.FullName; GuestRelativePath=$relative; SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
        })
        if($ContinuationScenarioPath){
            $continuation=Get-Item -LiteralPath $ContinuationScenarioPath -ErrorAction Stop
            if($continuation.PSIsContainer -or $continuation.Extension -ine '.ps1' -or ($continuation.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid initially bound continuation scenario.'}
            $evidence.Files+=@{Name=$continuation.FullName;GuestRelativePath='continuation.ps1';SHA256=(Get-FileHash -LiteralPath $continuation.FullName).Hash}
            $context.ContinuationScenarioPath=$continuation.FullName
        }
        $context.Files = $evidence.Files
        # Reserve identity again under lock, before any reset/start.
        $phase = 'IdentityPreflight'
        Write-TestVmProgress $evidence $output $phase
        $current = Invoke-TestVmOperationLocked 'Inspect' $context $OperationTimeoutSeconds
        if ($current.Id -ne $context.VmId -or $current.CheckpointId -ne $context.CheckpointId -or $current.Name -cne $VmName) { throw 'VM/checkpoint changed during preflight.' }
        # Authenticate against the currently running guest BEFORE restoring it. Off guests fail preflight.
        $phase = 'CredentialPreflight'
        Write-TestVmProgress $evidence $output $phase
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
        Invoke-TestVmOperationLocked 'Preflight' $context $BootTimeoutSeconds | Out-Null
        $evidence.Events += 'PreflightPassed'
        $evidence | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $output 'run.json') -Encoding UTF8
        Write-TestVmJournal $statePath @{State='Dirty'; RunId=$evidence.RunId; CheckpointId=[string]$context.CheckpointId; Artifacts=$output}
        $started = $true
        if ($ResetPolicy -ne 'Never') {
            $phase = 'ResetBefore'
            Write-TestVmProgress $evidence $output $phase
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
            Invoke-TestVmOperationLocked 'Restore' $context $OperationTimeoutSeconds | Out-Null
            $evidence.Events += 'ResetBefore'
        }
        $phase = 'Readiness'
        Write-TestVmProgress $evidence $output $phase
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
        Invoke-TestVmOperationLocked 'Ready' $context $BootTimeoutSeconds | Out-Null
        $phase = 'Staging'
        Write-TestVmProgress $evidence $output $phase
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
        Invoke-TestVmOperationLocked 'Stage' $context $OperationTimeoutSeconds | Out-Null
        $evidence.Events += 'Staged'
        $held=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
        if($network -or $held.PSObject.Properties['network_connected']) {
            $phase = 'Network'
            Invoke-TestVmRunNetworkStage $network $evidence $output $context $OperationTimeoutSeconds
        }
        $phase = 'Scenario'
        Write-TestVmProgress $evidence $output $phase
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
        $result = @(Invoke-TestVmOperationLocked 'Execute' $context $ScenarioTimeoutSeconds)
        $code = 0
        if ($result.Count -ne 1 -or -not [int]::TryParse([string]$result[0], [ref]$code)) { throw (New-TestVmFailure 'MissingGuestExitCode') }
        $evidence.TestExitCode = $code
        $evidence.Events += 'ScenarioCompleted'
        $evidence.ExitCode = $evidence.TestExitCode
        if ($code -ne 0) { $evidence.FailureStage='Scenario'; $evidence.FailureCode=if ($code -eq 124) { 'GuestProcessTimeout' } else { 'ScenarioExitNonzero' } }
    } catch {
        # Exception text may contain remoting credentials, scenario output or provider bodies.
        $evidence.FailureStage = $phase
        $evidence.FailureCode = Get-TestVmFailureCode $_.Exception
        $evidence.FailureDetail = Get-TestVmFailureDetail $_.Exception
        $evidence.Events += 'RunFailed'
        $evidence.ExitCode = 1
        Write-Warning "VM run failed at $phase ($($evidence.FailureCode)). See sanitized lifecycle evidence; no exception payload is logged."
    } finally {
        if ($started) {
            try {
                Write-TestVmProgress $evidence $output 'Export'
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
                $exportResult=Invoke-TestVmOperationLocked 'Export' $context $OperationTimeoutSeconds
                if ($exportResult -and $exportResult.Diagnostics -eq 'Failed') {
                    $evidence.Diagnostics='Failed'; $evidence.ExitCode=1
                    if ($exportResult.Detail) { $evidence.DiagnosticsDetail=ConvertTo-TestVmSafeDetail $exportResult.Detail }
                } else { $evidence.Diagnostics='Succeeded' }
                $exported = $true
                $evidence.Export = 'Succeeded'
                $evidence.Events += 'ExportedToHost'
            } catch { $evidence.Export='Failed'; $evidence.ExportFailureCode=Get-TestVmFailureCode $_.Exception; $evidence.ExportFailureDetail=Get-TestVmFailureDetail $_.Exception; $evidence.ExitCode=1 }
            if ($exported -and $ResetPolicy -eq 'BeforeAndAfter' -and -not ($KeepOnFailure -and $evidence.ExitCode -ne 0)) {
                try {
                    Write-TestVmProgress $evidence $output 'ResetAfter'
            $null=Assert-TestVmGrant $context.VmId $ReservationPath $Token $Generation $context.CheckpointId
                    Invoke-TestVmOperationLocked 'Restore' $context $OperationTimeoutSeconds | Out-Null
                    $evidence.Events += 'ResetAfter'
                    if($network){Disconnect-TestVmNetwork $context $OperationTimeoutSeconds}
                    $evidence.Cleanup='Restored'
                    # A failed export remains dirty until an operator recovers/accepts the lost evidence.
                    if ($exported) {
                        Invoke-TestVmOperationLocked 'Ready' $context $BootTimeoutSeconds | Out-Null
                        Invoke-TestVmBaselineVerification $VerifyBaseline $context $OperationTimeoutSeconds
                        $evidence.Clean=$true
                    }
                } catch { $evidence.Cleanup='Failed'; $evidence.CleanupFailureCode=Get-TestVmFailureCode $_.Exception; $evidence.ExitCode=1 }
            } else { $evidence.Cleanup='RetainedDirty' }
        }
        if ($evidence.ProgressWriteFailed) { $evidence.ExitCode=1; $evidence.Clean=$false }
        $evidence.FinishedUtc=[DateTime]::UtcNow.ToString('o')
        try {
            if (Test-Path -LiteralPath $output) { Write-TestVmProgress $evidence $output 'Finished' }
            if ($evidence.Clean) { Write-TestVmJournal $statePath @{State='Clean'; RunId=$evidence.RunId; CheckpointId=[string]$context.CheckpointId; Artifacts=$output} }
        } finally {
            try {
                if ($started -and ($evidence.Export -eq 'Failed' -or $evidence.Cleanup -eq 'Failed' -or $evidence.ProgressWriteFailed -or ($network -and $evidence.Network.DisconnectFailed))) {
                    if($network){Disconnect-TestVmBlockedRunNetwork $evidence.Network $context $OperationTimeoutSeconds}
                    $held=Read-TestVmLease $ReservationPath
                    if ($held.token -ceq $Token -and $held.generation -eq $Generation) {$held.state='Blocked';Write-TestVmLease $ReservationPath $held}
                }
            } finally {$lock.ReleaseMutex();$lock.Dispose()}
        }
    }
    [pscustomobject]$evidence
}
