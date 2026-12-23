<# One attended test run on a Vilya lab slot, with one UAC prompt (#430). The lab runbook is docs/lab/RUNBOOK.md.

   Usage, from a normal Windows PowerShell 5.1 window (the script asks for UAC itself):
     powershell -NoProfile -File <engine>\Invoke-LabTest.ps1 -Slot 01 -ScenarioPath <scenario.ps1> -PayloadPath <payload folder>
   Read-only check, no UAC, no change:
     powershell -NoProfile -File <engine>\Invoke-LabTest.ps1 -Slot 01 -CheckOnly

   Sequence (README "Attended cycle with the canonical entries"): start check, Reserve, Checkpoint-TestVm (this run's
   own checkpoint), guarded Ready, Invoke-TestVm -NamePrefix 'narya-lab-', Complete-TestVmReservation with the slot's
   standard verifier, read-back. The checked return removes this run's checkpoint (#424).
   No retry, no force, no Reconcile and no Resume. A failed step stops the run and leaves the lease as the engine left it.
   The reservation token goes to no output and no evidence file.
   Exit codes: 0 passed, 2 returned with a failed scenario, 1 stopped. #>
[CmdletBinding()]
param(
    [ValidatePattern('^[0-9]{2}$')][string]$Slot = '01',
    [string]$ScenarioPath,
    [string]$PayloadPath,
    [ValidatePattern('^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')][string]$OwnerRepo = 'jerrodtuck/vilya',
    [ValidatePattern('^[A-Za-z0-9_.-]{1,40}$')][string]$Issue = 'manual',
    [string]$ArtifactsRoot = (Join-Path $env:LOCALAPPDATA 'Vilya\Lab\runs'),
    [ValidatePattern('^[A-Za-z0-9_.-]{1,64}$')][string]$BuildId = 'lab-test',
    [int]$ScenarioTimeoutSeconds = 1800,
    [ValidateRange(1, 24)][int]$ExpiresHours = 2,
    [switch]$CheckOnly,
    [switch]$Elevated,
    [ValidatePattern('^\d{8}T\d{6}Z$')][string]$RunStamp
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$script:LabEngineRoot = $PSScriptRoot
$script:LabEntryPath = $PSCommandPath
$script:LabSlotsPath = Join-Path $PSScriptRoot 'lab-slots.json'
# The guest shuts itself down about 60 minutes after boot (#424 comment 7902408180). A scenario must end well before that.
$script:LabMaxScenarioSeconds = 3000
$script:LabStuckSlotHelp = 'The slot is not Available. Do not edit a lease file. Read docs/lab/RUNBOOK.md, section "A stuck slot".'

# ---------- Seams: each one is the only place that touches the host, Hyper-V or an engine entry. Tests replace them. ----------
function Test-LabAdmin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Start-LabElevated([string[]]$ArgumentList) {
    $psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    (Start-Process -FilePath $psExe -Verb RunAs -Wait -PassThru -ArgumentList $ArgumentList).ExitCode
}
function Invoke-LabEntry([string]$Name, [hashtable]$Parameters) {
    & (Join-Path $script:LabEngineRoot "$Name.ps1") @Parameters
}
# Hyper-V reads only. The current disks must be children of the baseline disks at the same controller slots.
function Get-LabVmFacts([guid]$VmId, [guid]$BaselineId) {
    $vm = Get-VM -Id $VmId -ErrorAction Stop
    $all = @(Get-VMSnapshot -VM $vm -ErrorAction Stop | Sort-Object CreationTime)
    $base = @($all | Where-Object { $_.Id -eq $BaselineId })
    $chain = $base.Count -eq 1
    foreach ($disk in @(Get-VMHardDiskDrive -VM $vm)) {
        $parent = [string](Get-VHD -Path $disk.Path).ParentPath
        $baseDisk = @(if ($base.Count -eq 1) { $base[0].HardDrives | Where-Object { $_.ControllerType -eq $disk.ControllerType -and $_.ControllerNumber -eq $disk.ControllerNumber -and $_.ControllerLocation -eq $disk.ControllerLocation } })
        if ($baseDisk.Count -ne 1 -or $parent -ine [string]$baseDisk[0].Path) { $chain = $false }
    }
    [pscustomobject]@{
        Name = [string]$vm.Name; State = [string]$vm.State; ParentId = [string]$vm.ParentSnapshotId
        BaselineName = $(if ($base.Count -eq 1) { [string]$base[0].Name } else { $null }); ChainDescendsFromBaseline = $chain
        Checkpoints = @($all | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Name; Id = [string]$_.Id } })
    }
}

# ---------- Helpers ----------
function Get-LabSlot([string]$Slot) {
    $doc = Get-Content -LiteralPath $script:LabSlotsPath -Raw | ConvertFrom-Json
    $entry = @($doc.slots | Where-Object { $_.slot -eq $Slot })
    if ($entry.Count -ne 1) { throw "lab-slots.json has no single entry for slot $Slot." }
    [pscustomobject]@{
        Slot = $Slot; HostId = [string]$doc.host_id; VmId = [guid]$entry[0].vm_id; VmName = [string]$entry[0].vm_name
        BaselineId = [guid]$entry[0].baseline_checkpoint_id; BaselineName = [string]$entry[0].baseline_checkpoint_name
    }
}
function Get-LabCredentialPath([guid]$VmId) { Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$VmId.bin" }
function Protect-LabText([string]$Text, $Tokens) {
    if ($null -eq $Text) { return $Text }
    foreach ($t in @($Tokens)) { if ($t) { $Text = $Text.Replace([string]$t, '[REDACTED-TOKEN]') } }
    $Text
}
function Write-LabStage($State, [string]$Name, [string]$Status, $Detail = $null) {
    $line = Protect-LabText ([ordered]@{ Utc = [datetime]::UtcNow.ToString('o'); Stage = $Name; Status = $Status; Detail = $Detail } | ConvertTo-Json -Depth 8 -Compress) $State.Tokens
    if ($State.StagesPath) { Add-Content -LiteralPath $State.StagesPath -Value $line -Encoding UTF8 }
    Write-Host ('[{0}] {1} {2}' -f [datetime]::UtcNow.ToString('HH:mm:ssZ'), $Name, $Status)
}
# The lease through the engine's read-only status entry. It has no token field.
function Get-LabLease([guid]$VmId) {
    $s = Invoke-LabEntry 'Get-TestVmReservation' @{ VmId = $VmId }
    [ordered]@{ State = [string]$s.state; Generation = [long]$s.generation; OwnerRepo = [string]$s.owner_repo; Issue = [string]$s.issue; Run = [string]$s.run; ExpiresUtc = [string]$s.expires_utc }
}
function Get-LatestJson([string]$Folder, [string]$Filter) {
    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) { return $null }
    $file = Get-ChildItem -LiteralPath $Folder -Filter $Filter -File | Sort-Object Name | Select-Object -Last 1
    if (-not $file) { return $null }
    [pscustomobject]@{ Name = $file.Name; Data = (Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json) }
}

# Read-only start check. Returns the result; it changes nothing.
function Test-LabStartState($SlotInfo, [string]$Run) {
    $problems = New-Object System.Collections.Generic.List[string]
    if ($env:COMPUTERNAME -ne $SlotInfo.HostId) { $problems.Add("Host is $env:COMPUTERNAME; lab-slots.json names $($SlotInfo.HostId).") }
    $facts = $null
    try { $facts = Get-LabVmFacts $SlotInfo.VmId $SlotInfo.BaselineId }
    catch { $problems.Add("The VM could not be read ($($_.Exception.Message)). Run the check in an elevated window; it still changes nothing.") }
    if ($facts) {
        if ($facts.Name -cne $SlotInfo.VmName) { $problems.Add('VM name differs from lab-slots.json.') }
        if ($facts.BaselineName -cne $SlotInfo.BaselineName) { $problems.Add('Baseline checkpoint ID or name differs from lab-slots.json.') }
        if ($facts.ParentId -ne [string]$SlotInfo.BaselineId) { $problems.Add('The current checkpoint is not the baseline.') }
        if (-not $facts.ChainDescendsFromBaseline) { $problems.Add('The current disk does not descend from the baseline disk.') }
        if (@($facts.Checkpoints | Where-Object { $_.Name -ceq $Run }).Count) { $problems.Add('A checkpoint with this run name exists.') }
    }
    $lease = $null
    try { $lease = Get-LabLease $SlotInfo.VmId; if ($lease.State -ne 'Available') { $problems.Add("Lease is $($lease.State); it must be Available.") } }
    catch { $problems.Add("The lease status could not be read ($($_.Exception.Message)). Run the check in an elevated window; it still changes nothing.") }
    if (-not (Test-Path -LiteralPath (Get-LabCredentialPath $SlotInfo.VmId) -PathType Leaf)) { $problems.Add('The slot credential file is missing.') }
    # The engine's own gate: the same measurement and the same minimum as Reserve (lab-slots.json, #424).
    $free = $null
    try { $free = Assert-TestVmFreeSpace -VmId $SlotInfo.VmId -Stage Reserve } catch { $problems.Add($_.Exception.Message) }
    [pscustomobject]@{
        Passed = ($problems.Count -eq 0); Problems = @($problems); Lease = $lease
        Detail = [ordered]@{
            Lease = $lease; VmState = $(if ($facts) { $facts.State } else { $null }); Parent = $(if ($facts) { $facts.ParentId } else { $null })
            ParentIsBaseline = [bool]($facts -and $facts.ParentId -eq [string]$SlotInfo.BaselineId)
            Checkpoints = $(if ($facts) { @($facts.Checkpoints) } else { @() })
            FreeGB = $(if ($free) { $free.FreeGB } else { $null }); FreeMinimumGB = $(if ($free) { $free.MinimumGB } else { $null }); Problems = @($problems)
        }
    }
}

# Read-back after the checked return. Reads only; returns the evidence record and each problem found.
function Test-LabReturnState($SlotInfo, [string]$Run, [string]$Artifacts, [long]$Generation, $CheckpointsBefore) {
    $verification = Get-LatestJson $Artifacts 'baseline-verification-*.json'
    $lease = Get-LabLease $SlotInfo.VmId
    $facts = Get-LabVmFacts $SlotInfo.VmId $SlotInfo.BaselineId
    $after = @($facts.Checkpoints)
    $kept = @($CheckpointsBefore | Where-Object { $id = $_.Id; @($after | Where-Object { $_.Id -eq $id }).Count -eq 1 }).Count -eq @($CheckpointsBefore).Count
    # The checked return removes this run's checkpoint (#424). A checkpoint that it keeps must be recorded as Retained, with a reason.
    $removal = Get-LatestJson $Artifacts 'run-checkpoint-removal-*.json'
    $outcome = if ($removal) { @($removal.Data.outcomes | Where-Object { $_.name -ceq $Run }) | Select-Object -First 1 } else { $null }
    $runCheckpoint = if (-not @($after | Where-Object { $_.Name -ceq $Run }).Count) { 'Removed' } elseif ($outcome -and $outcome.disposition -eq 'Retained' -and $outcome.reason) { "Retained: $($outcome.reason)" } else { 'PresentNotRecorded' }
    $parentIsBaseline = $facts.ParentId -eq [string]$SlotInfo.BaselineId
    $verifierPassed = if ($verification) { [bool]$verification.Data.Passed } else { $null }
    $problems = @()
    if ($lease.State -ne 'Available' -or $lease.Generation -ne $Generation) { $problems += "Lease is $($lease.State) at generation $($lease.Generation)." }
    if (-not $parentIsBaseline) { $problems += 'The current checkpoint is not the baseline.' }
    if (-not $kept) { $problems += 'A checkpoint from before the run is gone.' }
    if ($runCheckpoint -eq 'PresentNotRecorded') { $problems += 'The run checkpoint is still present and the return did not record it as Retained.' }
    if (-not $verifierPassed) { $problems += 'The baseline verification evidence does not show a pass.' }
    [pscustomobject]@{
        Problems = $problems
        Record = [ordered]@{ Lease = $lease; VmState = $facts.State; Parent = $facts.ParentId; ParentIsBaseline = $parentIsBaseline; Checkpoints = $after; EarlierCheckpointsKept = $kept
            RunCheckpoint = $runCheckpoint; RemovalReceipt = $(if ($removal) { $removal.Name } else { $null }); VerifierFile = $(if ($verification) { $verification.Name } else { $null }); VerifierPassed = $verifierPassed }
    }
}

function Invoke-LabCheck($SlotInfo, [string]$Run) {
    Write-Host "Read-only check for slot $($SlotInfo.Slot) ($($SlotInfo.VmName)). Nothing is changed."
    $check = Test-LabStartState $SlotInfo $Run
    $d = $check.Detail
    if ($d.Lease) { Write-Host "Lease: $($d.Lease.State), generation $($d.Lease.Generation)." }
    if ($d.VmState) { Write-Host "VM: $($d.VmState). Current checkpoint is the baseline: $($d.ParentIsBaseline)." }
    foreach ($c in @($d.Checkpoints)) { Write-Host "  checkpoint: $($c.Name)" }
    if ($null -ne $d.FreeGB) { Write-Host "Free space: $($d.FreeGB) GB (minimum $($d.FreeMinimumGB) GB)." }
    if (-not $check.Passed) {
        foreach ($p in $check.Problems) { Write-Host "  - $p" }
        Write-Host 'Start check failed.'
        return 1
    }
    Write-Host "Start check passed. The next run would be generation $($check.Lease.Generation + 1)."
    0
}

# The elevated run. Returns the exit code.
function Invoke-LabCycle($SlotInfo, [string]$Run, [string]$RunDir, $Options) {
    $vmId = $SlotInfo.VmId; $baselineId = $SlotInfo.BaselineId; $baselineName = $SlotInfo.BaselineName; $vmName = $SlotInfo.VmName
    $artifacts = Join-Path $RunDir 'artifacts'
    New-Item -ItemType Directory -Path $RunDir -Force | Out-Null
    $state = @{ StagesPath = (Join-Path $RunDir 'stages.jsonl'); Tokens = (New-Object System.Collections.Generic.List[string]) }
    $summaryPath = Join-Path $RunDir 'summary.json'
    $transcriptPath = Join-Path $RunDir 'transcript.txt'
    $summary = [ordered]@{ Slot = $SlotInfo.Slot; VmId = [string]$vmId; Run = $Run; OwnerRepo = $Options.OwnerRepo; Issue = $Options.Issue; StartedUtc = [datetime]::UtcNow.ToString('o'); Evidence = $RunDir
        Outcome = 'stopped'; StoppedAt = $null; Failure = $null; Generation = $null; RunId = $null; TestExitCode = $null; VerifierPassed = $null; RunCheckpoint = $null; FinalLeaseState = $null }
    $stage = 'Entry'; $exitCode = 1; $transcript = $false
    try { Start-Transcript -LiteralPath $transcriptPath | Out-Null; $transcript = $true } catch { Write-Host 'No transcript for this run.' }
    try {
        Write-LabStage $state 'Entry' 'info' ([ordered]@{ Slot = $SlotInfo.Slot; VmId = [string]$vmId; VmName = $vmName; Baseline = [string]$baselineId; Run = $Run; OwnerRepo = $Options.OwnerRepo; Issue = $Options.Issue
            PS = $PSVersionTable.PSVersion.ToString(); Engine = $script:LabEngineRoot; ScenarioPath = $Options.ScenarioPath; ScenarioSha256 = (Get-FileHash -LiteralPath $Options.ScenarioPath -Algorithm SHA256).Hash
            PayloadPath = $Options.PayloadPath; PayloadFiles = @(Get-ChildItem -LiteralPath $Options.PayloadPath -Recurse -File -Force).Count; ScenarioTimeoutSeconds = $Options.ScenarioTimeoutSeconds })

        $stage = 'StartCheck'
        $check = Test-LabStartState $SlotInfo $Run
        Write-LabStage $state 'StartCheck' $(if ($check.Passed) { 'pass' } else { 'fail' }) $check.Detail
        if (-not $check.Passed) { foreach ($p in $check.Problems) { Write-Host "  - $p" }; throw 'Start check failed. Nothing was changed.' }
        $before = $check.Lease
        $checkpointsBefore = @($check.Detail.Checkpoints)

        $stage = 'Reserve'
        Write-LabStage $state 'Reserve' 'start'
        $grant = Invoke-LabEntry 'Reserve-TestVm' @{ VmId = $vmId; BaselineCheckpointId = $baselineId; OwnerRepo = $Options.OwnerRepo; Issue = $Options.Issue; Session = 'Invoke-LabTest.ps1'; Run = $Run; ExpiresUtc = [datetime]::UtcNow.AddHours($Options.ExpiresHours) }
        $token = [string]$grant.Token; $state.Tokens.Add($token)
        $summary.Generation = $grant.Generation
        $status = Get-LabLease $vmId
        Write-LabStage $state 'Reserve' 'readback' ([ordered]@{ Generation = $grant.Generation; Lease = $status })
        if ($status.State -ne 'Reserved' -or $grant.Generation -ne ($before.Generation + 1) -or $status.Generation -ne $grant.Generation -or $status.Run -ne $Run) { throw 'Reservation read-back mismatch.' }
        $grantParameters = @{ ReservationPath = $grant.ReservationPath; Token = $token; Generation = $grant.Generation }

        $stage = 'Checkpoint'
        Write-LabStage $state 'Checkpoint' 'start' @{ RunCheckpointName = $Run }
        $null = Invoke-LabEntry 'Checkpoint-TestVm' (@{ VmId = $vmId; BaselineCheckpointId = $baselineId; RunCheckpointName = $Run } + $grantParameters)
        $runCheckpoint = @((Get-LabVmFacts $vmId $baselineId).Checkpoints | Where-Object { $_.Name -ceq $Run })
        if ($runCheckpoint.Count -ne 1) { throw 'Run checkpoint was not created.' }
        Write-LabStage $state 'Checkpoint' 'pass' @{ Id = $runCheckpoint[0].Id }

        $stage = 'StartVm'
        $verifier = New-TestVmStandardBaselineVerifier -VmId $vmId
        $verifierText = $verifier.ToString()
        if (-not $verifierText.Contains((Join-Path $script:LabEngineRoot 'TestVm.BaselineVerifier.ps1')) -or -not $verifierText.Contains("Slot='$($SlotInfo.Slot)'")) { throw 'The verifier does not name this engine and slot.' }
        $credential = Get-TestVmCredentialFile (Get-LabCredentialPath $vmId) 'lab-admin' $vmId
        Write-LabStage $state 'StartVm' 'start'
        $startContext = @{ VmId = $vmId; VmName = $vmName; CheckpointId = $baselineId; CheckpointName = $baselineName; Credential = $credential } + $grantParameters
        Invoke-TestVmOperation -Action Ready -Context $startContext -TimeoutSeconds 600 | Out-Null
        Write-LabStage $state 'StartVm' 'pass'

        $stage = 'Invoke'
        Write-LabStage $state 'Invoke' 'start'
        $invoke = Invoke-LabEntry 'Invoke-TestVm' (@{ ScenarioPath = $Options.ScenarioPath; PayloadPath = $Options.PayloadPath; CheckpointName = $baselineName; VmName = $vmName; VmId = $vmId
                NamePrefix = 'narya-lab-'; ResetPolicy = 'Before'; ArtifactsPath = $artifacts; BuildId = $Options.BuildId; BootTimeoutSeconds = 600; ScenarioTimeoutSeconds = $Options.ScenarioTimeoutSeconds
                OperationTimeoutSeconds = 600; VerifyBaseline = $verifier; GuestOnly = $true } + $grantParameters)
        $result = @($invoke | Where-Object { $_ -and $_.PSObject.Properties['RunId'] }) | Select-Object -Last 1
        if (-not $result) { throw 'Invoke returned no result.' }
        $result = $result | Select-Object RunId, TestExitCode, ExitCode, Export, Cleanup, Clean
        $summary.RunId = $result.RunId; $summary.TestExitCode = $result.TestExitCode
        Write-LabStage $state 'Invoke' 'result' $result
        # A failed scenario is a test result and still gets the checked return. A run without an exported result does not:
        # Complete would export again, which is a retry. Stop and keep the evidence.
        if (-not $result.RunId -or $result.Export -ne 'Succeeded') { throw "Invoke did not export its result (Export=$($result.Export)). The lease stays Reserved." }

        $stage = 'Complete'
        Write-LabStage $state 'Complete' 'start'
        $returnContext = @{ VmId = $vmId; VmName = $vmName; CheckpointId = $baselineId; CheckpointName = $baselineName; Credential = $credential
            GuestRoot = ('C:\ProgramData\NaryaTestRuns\' + $result.RunId); ArtifactsPath = [IO.Path]::GetFullPath($artifacts) }
        $null = Invoke-LabEntry 'Complete-TestVmReservation' (@{ VmId = $vmId; BaselineCheckpointId = $baselineId; Context = $returnContext; VerifyBaseline = $verifier; TimeoutSeconds = 600 } + $grantParameters)
        Write-LabStage $state 'Complete' 'pass'

        $stage = 'ReadBack'
        $readBack = Test-LabReturnState $SlotInfo $Run $artifacts $grant.Generation $checkpointsBefore
        $summary.VerifierPassed = $readBack.Record.VerifierPassed; $summary.RunCheckpoint = $readBack.Record.RunCheckpoint; $summary.FinalLeaseState = $readBack.Record.Lease.State
        Write-LabStage $state 'ReadBack' 'info' $readBack.Record
        if ($readBack.Problems.Count) { throw ('Read-back after the return is not the expected state: ' + ($readBack.Problems -join ' ')) }
        if ($result.TestExitCode -eq 0) { $summary.Outcome = 'passed'; $exitCode = 0 } else { $summary.Outcome = 'returned-scenario-failed'; $exitCode = 2 }
    } catch {
        $summary.StoppedAt = $stage
        $summary.Failure = [ordered]@{ Stage = $stage; Class = $_.Exception.GetType().Name; Message = (Protect-LabText $_.Exception.Message $state.Tokens) }
        Write-LabStage $state 'Failure' 'fail' $summary.Failure
    } finally {
        try {
            $end = Get-LabLease $vmId; $summary.FinalLeaseState = $end.State
            $facts = Get-LabVmFacts $vmId $baselineId
            Write-LabStage $state 'EndState' 'info' ([ordered]@{ Lease = $end; VmState = $facts.State; Parent = $facts.ParentId; Checkpoints = @($facts.Checkpoints) })
        } catch { Write-LabStage $state 'EndState' 'fail' @{ Class = $_.Exception.GetType().Name } }
        $summary.FinishedUtc = [datetime]::UtcNow.ToString('o')
        Set-Content -LiteralPath $summaryPath -Value (Protect-LabText ($summary | ConvertTo-Json -Depth 10) $state.Tokens) -Encoding UTF8
        Write-LabStage $state 'Outcome' $summary.Outcome
        if ($transcript) {
            try { Stop-Transcript | Out-Null } catch { Write-Host 'The transcript did not stop cleanly.' }
            if (Test-Path -LiteralPath $transcriptPath) { [IO.File]::WriteAllText($transcriptPath, (Protect-LabText ([IO.File]::ReadAllText($transcriptPath)) $state.Tokens)) }
        }
        Write-Host ''
        Write-Host "Outcome: $($summary.Outcome). Run: $Run. Scenario exit code: $($summary.TestExitCode). Lease: $($summary.FinalLeaseState)."
        if ($summary.Outcome -eq 'stopped') {
            Write-Host "Stopped at $($summary.StoppedAt): $($summary.Failure.Message)"
            Write-Host 'Nothing was retried or forced.'
            if ($summary.FinalLeaseState -ne 'Available') { Write-Host $script:LabStuckSlotHelp }
        }
        Write-Host "Evidence: $RunDir"
    }
    $exitCode
}

function Invoke-LabTest {
    param([string]$Slot, [string]$ScenarioPath, [string]$PayloadPath, [string]$OwnerRepo, [string]$Issue, [string]$ArtifactsRoot, [string]$BuildId,
        [int]$ScenarioTimeoutSeconds, [int]$ExpiresHours, [switch]$CheckOnly, [switch]$Elevated, [string]$RunStamp)
    $slotInfo = Get-LabSlot $Slot
    if (-not $RunStamp) { $RunStamp = [datetime]::UtcNow.ToString('yyyyMMddTHHmmssZ') }
    $run = "$Issue-$Slot-run-$RunStamp"
    if ($CheckOnly) { return (Invoke-LabCheck $slotInfo $run) }

    if (-not $ScenarioPath -or -not (Test-Path -LiteralPath $ScenarioPath -PathType Leaf)) { throw 'ScenarioPath must name an existing scenario file.' }
    if (-not $PayloadPath -or -not (Test-Path -LiteralPath $PayloadPath -PathType Container)) { throw 'PayloadPath must name an existing folder.' }
    if ($ScenarioTimeoutSeconds -lt 60 -or $ScenarioTimeoutSeconds -gt $script:LabMaxScenarioSeconds) {
        throw "ScenarioTimeoutSeconds must be from 60 to $($script:LabMaxScenarioSeconds). The guest shuts down about 60 minutes after boot."
    }
    if ($ExpiresHours * 3600 -lt $ScenarioTimeoutSeconds + 2400) { throw 'ExpiresHours is too short for ScenarioTimeoutSeconds plus about 40 minutes of start and return time.' }
    $ScenarioPath = (Resolve-Path -LiteralPath $ScenarioPath).ProviderPath
    $PayloadPath = (Resolve-Path -LiteralPath $PayloadPath).ProviderPath.TrimEnd('\')
    $ArtifactsRoot = [IO.Path]::GetFullPath($ArtifactsRoot).TrimEnd('\')
    $runDir = Join-Path $ArtifactsRoot "$Slot-$RunStamp"

    # One UAC prompt: relaunch elevated, wait, print the outcome.
    if (-not (Test-LabAdmin)) {
        if ($Elevated) { throw 'The elevated relaunch is not elevated. Stop.' }
        $q = { param([string]$v) '"' + $v + '"' }
        $argList = @('-NoProfile', '-File', (& $q $script:LabEntryPath), '-Slot', $Slot, '-ScenarioPath', (& $q $ScenarioPath), '-PayloadPath', (& $q $PayloadPath),
            '-OwnerRepo', $OwnerRepo, '-Issue', $Issue, '-ArtifactsRoot', (& $q $ArtifactsRoot), '-BuildId', $BuildId,
            '-ScenarioTimeoutSeconds', $ScenarioTimeoutSeconds, '-ExpiresHours', $ExpiresHours, '-RunStamp', $RunStamp, '-Elevated')
        Write-Host "Requesting elevation (UAC) for a slot $Slot test run. Approve the prompt. Do not click inside the new window. Evidence: $runDir"
        $code = Start-LabElevated $argList
        $summaryFile = Join-Path $runDir 'summary.json'
        if (Test-Path -LiteralPath $summaryFile) {
            $s = Get-Content -LiteralPath $summaryFile -Raw | ConvertFrom-Json
            Write-Host "Outcome: $($s.Outcome). Run: $($s.Run). Scenario exit code: $($s.TestExitCode). Lease: $($s.FinalLeaseState)."
            if ($s.Outcome -eq 'stopped' -and $s.FinalLeaseState -ne 'Available') { Write-Host $script:LabStuckSlotHelp }
        } else { Write-Host 'No summary was written. Read the evidence folder.' }
        Write-Host "Exit code $code. Evidence: $runDir"
        return $code
    }
    $options = @{ OwnerRepo = $OwnerRepo; Issue = $Issue; ScenarioPath = $ScenarioPath; PayloadPath = $PayloadPath; BuildId = $BuildId; ScenarioTimeoutSeconds = $ScenarioTimeoutSeconds; ExpiresHours = $ExpiresHours }
    Invoke-LabCycle $slotInfo $run $runDir $options
}

# A click in a console with QuickEdit on pauses all output, and with it the run. Turn QuickEdit off for this window only.
function Disable-LabQuickEdit {
    try {
        $sig = '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int h); [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);'
        $k = Add-Type -MemberDefinition $sig -Name ConsoleModeLabTest -Namespace VilyaLab -PassThru
        $h = $k::GetStdHandle(-10); [uint32]$mode = 0
        if ($k::GetConsoleMode($h, [ref]$mode)) { $null = $k::SetConsoleMode($h, [uint32](($mode -band 0xFFFFFFBF) -bor 0x80)) }
    } catch { Write-Host 'Could not turn QuickEdit off. Do not click inside this window while it runs.' }
}

# A test dot-sources this file to load the functions only.
if ($MyInvocation.InvocationName -eq '.') { return }

. "$PSScriptRoot\TestVm.Common.ps1"; . "$PSScriptRoot\TestVm.Transport.ps1"; . "$PSScriptRoot\TestVm.Runner.ps1"; . "$PSScriptRoot\TestVm.BaselineVerifier.ps1"
$code = 1
try {
    if ($Elevated) { Disable-LabQuickEdit; $Host.UI.RawUI.WindowTitle = "Invoke-LabTest slot $Slot (do not click inside; it waits for Enter at the end)" }
    $code = Invoke-LabTest -Slot $Slot -ScenarioPath $ScenarioPath -PayloadPath $PayloadPath -OwnerRepo $OwnerRepo -Issue $Issue -ArtifactsRoot $ArtifactsRoot -BuildId $BuildId `
        -ScenarioTimeoutSeconds $ScenarioTimeoutSeconds -ExpiresHours $ExpiresHours -CheckOnly:$CheckOnly -Elevated:$Elevated -RunStamp $RunStamp
} catch {
    Write-Host "Invoke-LabTest: $($_.Exception.Message)" -ForegroundColor Red
    $code = 1
} finally {
    if ($Elevated) { Read-Host 'Press Enter to close this window' | Out-Null }
}
exit $code
