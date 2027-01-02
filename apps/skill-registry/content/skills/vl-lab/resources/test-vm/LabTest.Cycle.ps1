<# The elevated run of Invoke-LabTest.ps1 (#430): each stage from Entry to ReadBack, then the evidence.
   Only that entry loads this file. The functions share one cycle table, $Cycle. A stage throws to stop the run. #>

function New-LabCycle($SlotInfo, [string]$Run, [string]$RunDir, $Options) {
    New-Item -ItemType Directory -Path $RunDir -Force | Out-Null
    @{
        Slot = $SlotInfo; Run = $Run; RunDir = $RunDir; Options = $Options
        Artifacts = (Join-Path $RunDir 'artifacts'); SummaryPath = (Join-Path $RunDir 'summary.json'); TranscriptPath = (Join-Path $RunDir 'transcript.txt')
        State = @{ StagesPath = (Join-Path $RunDir 'stages.jsonl'); Tokens = (New-Object System.Collections.Generic.List[string]) }
        Summary = [ordered]@{ Slot = $SlotInfo.Slot; VmId = [string]$SlotInfo.VmId; Run = $Run; OwnerRepo = $Options.OwnerRepo; Issue = $Options.Issue; StartedUtc = [datetime]::UtcNow.ToString('o'); Evidence = $RunDir
            Outcome = 'stopped'; StoppedAt = $null; Failure = $null; Generation = $null; RunId = $null; TestExitCode = $null; VerifierPassed = $null; RunCheckpoint = $null; FinalLeaseState = $null }
        Stage = 'Entry'; ExitCode = 1; Transcript = $false
        CheckpointsBefore = @(); LeaseBefore = $null; GrantParameters = $null; Generation = $null; Verifier = $null; Credential = $null; Result = $null
    }
}

# Entry record and the read-only start check.
function Test-LabCycleStart($Cycle) {
    $slot = $Cycle.Slot; $options = $Cycle.Options
    Write-LabStage $Cycle.State 'Entry' 'info' ([ordered]@{ Slot = $slot.Slot; VmId = [string]$slot.VmId; VmName = $slot.VmName; Baseline = [string]$slot.BaselineId; Run = $Cycle.Run; OwnerRepo = $options.OwnerRepo; Issue = $options.Issue
        PS = $PSVersionTable.PSVersion.ToString(); Engine = $script:LabEngineRoot; ScenarioPath = $options.ScenarioPath; ScenarioSha256 = (Get-FileHash -LiteralPath $options.ScenarioPath -Algorithm SHA256).Hash
        PayloadPath = $options.PayloadPath; PayloadFiles = @(Get-ChildItem -LiteralPath $options.PayloadPath -Recurse -File -Force).Count; ScenarioTimeoutSeconds = $options.ScenarioTimeoutSeconds })

    $Cycle.Stage = 'StartCheck'
    $check = Test-LabStartState $slot $Cycle.Run
    Write-LabStage $Cycle.State 'StartCheck' $(if ($check.Passed) { 'pass' } else { 'fail' }) $check.Detail
    if (-not $check.Passed) { foreach ($p in $check.Problems) { Write-Host "  - $p" }; throw 'Start check failed. Nothing was changed.' }
    $Cycle.LeaseBefore = $check.Lease
    $Cycle.CheckpointsBefore = @($check.Detail.Checkpoints)
    # Made before Reserve: a refusal here leaves the slot Available.
    $Cycle.Verifier = New-TestVmStandardBaselineVerifier -VmId $slot.VmId
    $verifierText = $Cycle.Verifier.ToString()
    if (-not $verifierText.Contains((Join-Path $script:LabEngineRoot 'TestVm.BaselineVerifier.ps1').Replace("'", "''")) -or -not $verifierText.Contains("Slot='$($slot.Slot)'")) { throw 'The verifier does not name this engine and slot.' }
    $Cycle.Credential = Get-TestVmCredentialFile (Get-LabCredentialPath $slot.VmId) $slot.GuestUser $slot.VmId
}

# Reservation with read-back, then this run's own checkpoint.
function New-LabCycleReservation($Cycle) {
    $vmId = $Cycle.Slot.VmId; $baselineId = $Cycle.Slot.BaselineId; $run = $Cycle.Run; $options = $Cycle.Options

    $Cycle.Stage = 'Reserve'
    Write-LabStage $Cycle.State 'Reserve' 'start'
    $grant = Invoke-LabEntry 'Reserve-TestVm' @{ VmId = $vmId; BaselineCheckpointId = $baselineId; OwnerRepo = $options.OwnerRepo; Issue = $options.Issue; Session = 'Invoke-LabTest.ps1'; Run = $run; ExpiresUtc = [datetime]::UtcNow.AddHours($options.ExpiresHours) }
    $token = [string]$grant.Token; $Cycle.State.Tokens.Add($token)
    $Cycle.Summary.Generation = $grant.Generation
    $status = Get-LabLease $vmId
    Write-LabStage $Cycle.State 'Reserve' 'readback' ([ordered]@{ Generation = $grant.Generation; Lease = $status })
    if ($status.State -ne 'Reserved' -or $grant.Generation -ne ($Cycle.LeaseBefore.Generation + 1) -or $status.Generation -ne $grant.Generation -or $status.Run -ne $run) { throw 'Reservation read-back mismatch.' }
    $Cycle.Generation = $grant.Generation
    $Cycle.GrantParameters = @{ ReservationPath = $grant.ReservationPath; Token = $token; Generation = $grant.Generation }

    $Cycle.Stage = 'Checkpoint'
    Write-LabStage $Cycle.State 'Checkpoint' 'start' @{ RunCheckpointName = $run }
    $parameters = $Cycle.GrantParameters
    $null = Invoke-LabEntry 'Checkpoint-TestVm' (@{ VmId = $vmId; BaselineCheckpointId = $baselineId; RunCheckpointName = $run } + $parameters)
    $runCheckpoint = @((Get-LabVmFacts $vmId $baselineId).Checkpoints | Where-Object { $_.Name -ceq $run })
    if ($runCheckpoint.Count -ne 1) { throw 'Run checkpoint was not created.' }
    Write-LabStage $Cycle.State 'Checkpoint' 'pass' @{ Id = $runCheckpoint[0].Id }
}

# The guarded Ready that starts the guest.
function Start-LabCycleVm($Cycle) {
    $slot = $Cycle.Slot
    $Cycle.Stage = 'StartVm'
    Write-LabStage $Cycle.State 'StartVm' 'start'
    $startContext = @{ VmId = $slot.VmId; VmName = $slot.VmName; CheckpointId = $slot.BaselineId; CheckpointName = $slot.BaselineName; Credential = $Cycle.Credential } + $Cycle.GrantParameters
    Invoke-TestVmOperation -Action Ready -Context $startContext -TimeoutSeconds 600 | Out-Null
    Write-LabStage $Cycle.State 'StartVm' 'pass'
}

function Invoke-LabCycleScenario($Cycle) {
    $slot = $Cycle.Slot; $options = $Cycle.Options
    $Cycle.Stage = 'Invoke'
    Write-LabStage $Cycle.State 'Invoke' 'start'
    $invoke = Invoke-LabEntry 'Invoke-TestVm' (@{ ScenarioPath = $options.ScenarioPath; PayloadPath = $options.PayloadPath; CheckpointName = $slot.BaselineName; VmName = $slot.VmName; VmId = $slot.VmId
            NamePrefix = $slot.VmName; ResetPolicy = 'Before'; ArtifactsPath = $Cycle.Artifacts; BuildId = $options.BuildId; BootTimeoutSeconds = 600; ScenarioTimeoutSeconds = $options.ScenarioTimeoutSeconds
            OperationTimeoutSeconds = 600; VerifyBaseline = $Cycle.Verifier; GuestOnly = $true; Credential = $Cycle.Credential } + $Cycle.GrantParameters)
    $result = @($invoke | Where-Object { $_ -and $_.PSObject.Properties['RunId'] }) | Select-Object -Last 1
    if (-not $result) { throw 'Invoke returned no result.' }
    $result = $result | Select-Object RunId, TestExitCode, ExitCode, Export, Cleanup, Clean
    $Cycle.Summary.RunId = $result.RunId; $Cycle.Summary.TestExitCode = $result.TestExitCode
    Write-LabStage $Cycle.State 'Invoke' 'result' $result
    # A failed scenario is a test result and still gets the checked return. A run without an exported result does not:
    # Complete would export again, which is a retry. Stop and keep the evidence.
    if (-not $result.RunId -or $result.Export -ne 'Succeeded') { throw "Invoke did not export its result (Export=$($result.Export))." }
    $Cycle.Result = $result
}

# The checked return, the read-back and the outcome.
function Complete-LabCycleReturn($Cycle) {
    $slot = $Cycle.Slot; $summary = $Cycle.Summary
    $Cycle.Stage = 'Complete'
    Write-LabStage $Cycle.State 'Complete' 'start'
    $returnContext = @{ VmId = $slot.VmId; VmName = $slot.VmName; CheckpointId = $slot.BaselineId; CheckpointName = $slot.BaselineName; Credential = $Cycle.Credential
        GuestRoot = ('C:\ProgramData\NaryaTestRuns\' + $Cycle.Result.RunId); ArtifactsPath = [IO.Path]::GetFullPath($Cycle.Artifacts) }
    $null = Invoke-LabEntry 'Complete-TestVmReservation' (@{ VmId = $slot.VmId; BaselineCheckpointId = $slot.BaselineId; Context = $returnContext; VerifyBaseline = $Cycle.Verifier; TimeoutSeconds = 600 } + $Cycle.GrantParameters)
    Write-LabStage $Cycle.State 'Complete' 'pass'

    $Cycle.Stage = 'ReadBack'
    $readBack = Test-LabReturnState $slot $Cycle.Run $Cycle.Artifacts $Cycle.Generation $Cycle.CheckpointsBefore
    $summary.VerifierPassed = $readBack.Record.VerifierPassed; $summary.RunCheckpoint = $readBack.Record.RunCheckpoint; $summary.FinalLeaseState = $readBack.Record.Lease.State
    Write-LabStage $Cycle.State 'ReadBack' 'info' $readBack.Record
    if ($readBack.Problems.Count) { throw ('Read-back after the return is not the expected state: ' + ($readBack.Problems -join ' ')) }
    # No scenario exit code means that the engine failed, not that the scenario failed.
    if ($null -eq $Cycle.Result.TestExitCode) { $Cycle.Stage = 'Invoke'; throw 'The scenario gave no exit code. The slot was returned. Read FailureStage and FailureCode in run.json in the artifacts folder.' }
    if ($Cycle.Result.TestExitCode -eq 0) { $summary.Outcome = 'passed'; $Cycle.ExitCode = 0 } else { $summary.Outcome = 'returned-scenario-failed'; $Cycle.ExitCode = 2 }
}

# Runs after a pass and after a stop: end state, summary, redacted transcript and the closing lines.
function Write-LabCycleEnd($Cycle) {
    $summary = $Cycle.Summary; $tokens = $Cycle.State.Tokens
    try {
        $end = Get-LabLease $Cycle.Slot.VmId; $summary.FinalLeaseState = $end.State
        $facts = Get-LabVmFacts $Cycle.Slot.VmId $Cycle.Slot.BaselineId
        Write-LabStage $Cycle.State 'EndState' 'info' ([ordered]@{ Lease = $end; VmState = $facts.State; Parent = $facts.ParentId; Checkpoints = @($facts.Checkpoints) })
    } catch { Write-LabStage $Cycle.State 'EndState' 'fail' @{ Class = $_.Exception.GetType().Name } }
    $summary.FinishedUtc = [datetime]::UtcNow.ToString('o')
    Set-Content -LiteralPath $Cycle.SummaryPath -Value (Protect-LabText ($summary | ConvertTo-Json -Depth 10) $tokens) -Encoding UTF8
    Write-LabStage $Cycle.State 'Outcome' $summary.Outcome
    if ($Cycle.Transcript) {
        try { Stop-Transcript | Out-Null } catch { Write-Host 'The transcript did not stop cleanly.' }
        if (Test-Path -LiteralPath $Cycle.TranscriptPath) { [IO.File]::WriteAllText($Cycle.TranscriptPath, (Protect-LabText ([IO.File]::ReadAllText($Cycle.TranscriptPath)) $tokens)) }
    }
    Write-Host ''
    Write-Host "Outcome: $($summary.Outcome). Run: $($Cycle.Run). Scenario exit code: $($summary.TestExitCode). Lease: $($summary.FinalLeaseState)."
    if ($summary.Outcome -eq 'stopped') {
        Write-Host "Stopped at $($summary.StoppedAt): $($summary.Failure.Message)"
        Write-Host 'Nothing was retried or forced.'
        if ($summary.FinalLeaseState -ne 'Available') { Write-Host $script:LabStuckSlotHelp }
    }
    Write-Host "Evidence: $($Cycle.RunDir)"
}

# The elevated run. Returns the exit code.
function Invoke-LabCycle($SlotInfo, [string]$Run, [string]$RunDir, $Options) {
    $cycle = New-LabCycle $SlotInfo $Run $RunDir $Options
    try { Start-Transcript -LiteralPath $cycle.TranscriptPath | Out-Null; $cycle.Transcript = $true } catch { Write-Host 'No transcript for this run.' }
    try {
        Test-LabCycleStart $cycle
        New-LabCycleReservation $cycle
        Start-LabCycleVm $cycle
        Invoke-LabCycleScenario $cycle
        Complete-LabCycleReturn $cycle
    } catch {
        $cycle.Summary.StoppedAt = $cycle.Stage
        $cycle.Summary.Failure = [ordered]@{ Stage = $cycle.Stage; Class = $_.Exception.GetType().Name; Message = (Protect-LabText $_.Exception.Message $cycle.State.Tokens) }
        Write-LabStage $cycle.State 'Failure' 'fail' $cycle.Summary.Failure
    } finally {
        Write-LabCycleEnd $cycle
    }
    $cycle.ExitCode
}
