<# One attended test run on a Vilya lab slot (#430). The lab runbook is docs/lab/RUNBOOK.md.
   A member of Hyper-V Administrators runs it with no UAC prompt (#414). An Administrator who is not elevated and is
   not in that group gets one UAC prompt. Each other caller is refused.

   Usage, from a normal Windows PowerShell 5.1 window:
     powershell -NoProfile -File <engine>\Invoke-LabTest.ps1 -Slot <slot> -ScenarioPath <scenario.ps1> -PayloadPath <payload folder>
   Read-only check, no UAC, no change:
     powershell -NoProfile -File <engine>\Invoke-LabTest.ps1 -Slot <slot> -CheckOnly
   Run files go in local\lab\<slot>-<UTC time> of the main clone of the repository that you are in.

   Sequence (README "Attended cycle with the canonical entries"): start check, Reserve, Checkpoint-TestVm (this run's
   own checkpoint), guarded Ready, Invoke-TestVm, Complete-TestVmReservation with the slot's
   standard verifier, read-back. The checked return removes this run's checkpoint (#424).
   The lab values (host, VM, baseline, guest user) come from the lab settings file of this computer (README,
   "Settings of your lab"). New work stops before any UAC prompt unless the file passed the read-only slot check.
   The run asks for no network (#436); there is no network option.
   No retry, no force, no Reconcile and no Resume. A failed step stops the run and leaves the lease as the engine left it.
   The reservation token goes to no output and no evidence file.
   Exit codes: 0 passed, 2 returned with a failed scenario, 1 stopped. #>
[CmdletBinding()]
param(
    [ValidatePattern('^[0-9]{2}$')][string]$Slot,
    [string]$ScenarioPath,
    [string]$PayloadPath,
    [ValidatePattern('^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')][string]$OwnerRepo = 'jerrodtuck/vilya',
    [ValidatePattern('^[A-Za-z0-9_.-]{1,40}$')][string]$Issue = 'manual',
    [string]$ArtifactsRoot,
    [ValidatePattern('^[A-Za-z0-9_.-]{1,64}$')][string]$BuildId = 'lab-test',
    [int]$ScenarioTimeoutSeconds = 1800,
    [ValidateRange(2, 24)][int]$ExpiresHours = 2,
    [switch]$CheckOnly,
    [switch]$Elevated,
    [ValidatePattern('^\d{8}T\d{6}Z$')][string]$RunStamp
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$script:LabEngineRoot = $PSScriptRoot
$script:LabEntryPath = $PSCommandPath
# A guest with a Windows evaluation image shuts itself down about 60 minutes after boot (#424 comment 7902408180).
# A scenario must end well before that.
$script:LabMaxScenarioSeconds = 3000
$script:LabStuckSlotHelp = 'The slot is not Available. Do not edit a lease file. Read https://github.com/jerrodtuck/vilya/blob/master/docs/lab/RUNBOOK.md, section "A stuck slot".'

. (Join-Path $PSScriptRoot 'TestVm.LabSettings.ps1')
. (Join-Path $PSScriptRoot 'LabTest.Cycle.ps1')

# ---------- Seams: each one is the only place that touches the host, Hyper-V or an engine entry. Tests replace them. ----------
function Get-LabPsEdition { [string]$PSVersionTable.PSEdition }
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
        # Invoke selects the VM and the baseline by name and needs one of each.
        SameNameVms = @(Get-VM -ErrorAction Stop | Where-Object { $_.Name -ceq $vm.Name }).Count
        SameNameBaselines = $(if ($base.Count -eq 1) { @($all | Where-Object { $_.Name -ceq $base[0].Name }).Count } else { 0 })
        # Adapters with a switch, on the VM and on the baseline checkpoint (#436).
        ConnectedAdapters = @(@(Get-VMNetworkAdapter -VM $vm -ErrorAction Stop) + @(if ($base.Count -eq 1) { Get-VMNetworkAdapter -VMSnapshot $base[0] -ErrorAction Stop }) | Where-Object { $_.SwitchName }).Count
        Checkpoints = @($all | ForEach-Object { [pscustomobject]@{ Name = [string]$_.Name; Id = [string]$_.Id } })
    }
}

# ---------- Helpers ----------
# The slot from settings that the engine reader already validated, so the values are those of the bytes that it read.
function Get-LabSlot($Settings, [string]$Slot) {
    $entry = @($Settings.Data.slots | Where-Object { [string]$_.slot -eq $Slot })
    if ($entry.Count -ne 1) { throw "The lab settings $($Settings.Path) have no slot $Slot." }
    [pscustomobject]@{
        Slot = $Slot; GuestUser = [string]$Settings.Data.guest_user; VmId = [guid]$entry[0].vm_id; VmName = [string]$entry[0].vm_name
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
    # The engine's own gate (#500): the settings file is the file that passed the slot check.
    try { $null = Assert-TestVmLabSettingsChecked } catch { $problems.Add($_.Exception.Message) }
    $facts = $null
    try { $facts = Get-LabVmFacts $SlotInfo.VmId $SlotInfo.BaselineId }
    catch { $problems.Add("The VM could not be read ($($_.Exception.Message)). Run the check as a member of the Hyper-V Administrators group or in an elevated window; it still changes nothing.") }
    if ($facts) {
        if ($facts.Name -cne $SlotInfo.VmName) { $problems.Add('VM name differs from the lab settings.') }
        if ($facts.BaselineName -cne $SlotInfo.BaselineName) { $problems.Add('Baseline checkpoint ID or name differs from the lab settings.') }
        # This run asks for no network, and the standard verifier refuses a connected adapter only after the run.
        if ($facts.ConnectedAdapters) { $problems.Add('A network adapter of the VM or of the baseline checkpoint is connected to a switch.') }
        if ($facts.SameNameVms -ne 1) { $problems.Add('Another VM has the same name; the VM name must be unique.') }
        if ($facts.SameNameBaselines -gt 1) { $problems.Add('Another checkpoint of the VM has the baseline name; that name must be unique.') }
        if ($facts.ParentId -ne [string]$SlotInfo.BaselineId) { $problems.Add('The current checkpoint is not the baseline.') }
        if (-not $facts.ChainDescendsFromBaseline) { $problems.Add('The current disk does not descend from the baseline disk.') }
        if (@($facts.Checkpoints | Where-Object { $_.Name -ceq $Run }).Count) { $problems.Add('A checkpoint with this run name exists.') }
    }
    $lease = $null
    try { $lease = Get-LabLease $SlotInfo.VmId; if ($lease.State -ne 'Available') { $problems.Add("Lease is $($lease.State); it must be Available.") } }
    catch {
        # The engine's VM lock is held: a run is in progress, so other rights do not help.
        if ($_.Exception.Message -like '*reserved by another process*') { $problems.Add("A run is in progress: another process holds this VM, so the lease was not read. Check again after it ends.") }
        else { $problems.Add("The lease status could not be read ($($_.Exception.Message)). Run the check as a member of the Hyper-V Administrators group or in an elevated window; it still changes nothing. A slot that was never reserved has no lease file: the operator runs the operator reset on it one time first.") }
    }
    # The engine reads the credential only after Reserve, so the same read is made here. It changes nothing.
    try { $null = Get-TestVmCredentialFile (Get-LabCredentialPath $SlotInfo.VmId) $SlotInfo.GuestUser $SlotInfo.VmId } catch { $problems.Add($_.Exception.Message) }
    # The engine's own gate: the same measurement and the same minimum as Reserve (the lab settings, #424).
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
    Write-Host "Baseline checkpoint that the slot settings name: $($SlotInfo.BaselineName)."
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

# The local files rule (#435): run files go in local/lab/<run>/ of the main clone of the repository that holds $Folder,
# also when $Folder is in a worktree. The Repo config row "Local folder" can give another name than local.
function Get-LabRunsRoot([string]$Folder) {
    $ErrorActionPreference = 'Continue' # Windows PowerShell 5.1: with Stop, redirected stderr of git ends the script.
    $found = @(& git -C $Folder rev-parse --path-format=absolute --git-common-dir --show-toplevel 2>$null)
    if ($LASTEXITCODE -ne 0 -or $found.Count -ne 2 -or (Split-Path $found[0] -Leaf) -ne '.git' -or -not (Test-Path -LiteralPath $found[0])) {
        throw "Run files go in local\lab of the main clone, and no main clone was found for '$Folder'. Run this from the main clone, or give -ArtifactsRoot."
    }
    $mainClone = [IO.Path]::GetFullPath((Split-Path $found[0] -Parent))
    $name = ''
    $config = @($mainClone, $found[1]) | ForEach-Object { Join-Path $_ 'docs\project-tracking\GITHUB-PROJECTS.md' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($config -and (Get-Content -LiteralPath $config -Raw -Encoding UTF8) -cmatch '(?m)^\|\s*\*{0,2}Local folder\*{0,2}\s*\|([^|]*)\|') {
        $name = (($Matches[1].Trim() -replace '`', '') -replace '\\', '/') -replace '^(\.?/)+', '' -replace '/+$', ''
    }
    if (-not $name) { $name = 'local' }
    if ([IO.Path]::IsPathRooted($name) -or ($name -split '/') -contains '..') { throw "The Local folder row leaves the main clone: $name" }
    [IO.Path]::GetFullPath((Join-Path (Join-Path $mainClone $name) 'lab'))
}

# The input refusals of Invoke-TestVmRun, made before Reserve: the engine makes them only after the guest starts,
# and the slot then stays Reserved.
function Assert-LabInputs([string]$ScenarioPath, [string]$PayloadPath, [string]$Artifacts) {
    $scenario = Get-Item -LiteralPath $ScenarioPath -Force
    if ($scenario.Extension -ne '.ps1') { throw 'Scenario must be a PowerShell script.' }
    $items = @($scenario, (Get-Item -LiteralPath $PayloadPath -Force)) + @(Get-ChildItem -LiteralPath $PayloadPath -Recurse -Force)
    if (@($items | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count) { throw 'Reparse points are not accepted in scenario/payload.' }
    if ($Artifacts.StartsWith($PayloadPath.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'The run folder must be outside the payload folder.' }
}

function Invoke-LabTest {
    param([string]$Slot, [string]$ScenarioPath, [string]$PayloadPath, [string]$OwnerRepo, [string]$Issue, [string]$ArtifactsRoot, [string]$BuildId,
        [int]$ScenarioTimeoutSeconds, [int]$ExpiresHours, [switch]$CheckOnly, [switch]$Elevated, [string]$RunStamp)
    if (-not $Slot) { throw 'Give -Slot with the number of the slot. The lab settings give the numbers.' }
    # New work stops here, before Reserve and before any UAC prompt. -CheckOnly reads on and reports it as a problem.
    $settings = if ($CheckOnly) { Read-TestVmLabSettings } else { Assert-TestVmLabSettingsChecked }
    $slotInfo = Get-LabSlot $settings $Slot
    if (-not $RunStamp) { $RunStamp = [datetime]::UtcNow.ToString('yyyyMMddTHHmmssZ') }
    $run = "$Issue-$Slot-run-$RunStamp"
    if ($CheckOnly) { return (Invoke-LabCheck $slotInfo $run) }

    if (-not $ScenarioPath -or -not (Test-Path -LiteralPath $ScenarioPath -PathType Leaf)) { throw 'ScenarioPath must name an existing scenario file.' }
    if (-not $PayloadPath -or -not (Test-Path -LiteralPath $PayloadPath -PathType Container)) { throw 'PayloadPath must name an existing folder.' }
    if ($ScenarioTimeoutSeconds -lt 60 -or $ScenarioTimeoutSeconds -gt $script:LabMaxScenarioSeconds) {
        throw "ScenarioTimeoutSeconds must be from 60 to $($script:LabMaxScenarioSeconds). A guest with an evaluation image shuts down about 60 minutes after boot."
    }
    # The engine refuses each return step after expiry. The return has two network disconnects of up to 600 s each (#436).
    if ($ExpiresHours * 3600 -lt $ScenarioTimeoutSeconds + 3600) { throw 'ExpiresHours is too short for ScenarioTimeoutSeconds plus about 60 minutes of start and return time.' }
    $ScenarioPath = (Resolve-Path -LiteralPath $ScenarioPath).ProviderPath
    $PayloadPath = (Resolve-Path -LiteralPath $PayloadPath).ProviderPath.TrimEnd('\')
    if (-not $ArtifactsRoot) { $ArtifactsRoot = Get-LabRunsRoot (Get-Location).ProviderPath }
    # A relative root is under the PowerShell location, which can differ from the process folder that .NET uses.
    $ArtifactsRoot = [IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ArtifactsRoot)).TrimEnd('\')
    $runDir = Join-Path $ArtifactsRoot "$Slot-$RunStamp"
    # The engine's own limit, checked here: Invoke would refuse the path only after Reserve and leave the slot Reserved.
    Assert-TestVmArtifactsPath (Join-Path $runDir 'artifacts') Context
    Assert-LabInputs $ScenarioPath $PayloadPath (Join-Path $runDir 'artifacts')

    # A caller with the host right runs here, with no UAC prompt (#414). An Administrator who can elevate gets one
    # prompt: relaunch elevated, wait, print the outcome. Each other caller is refused.
    if (-not (Test-TestVmHostRight)) {
        if ($Elevated) { throw 'The elevated relaunch is not elevated. Stop.' }
        if (-not (Get-TestVmHostToken).DenyOnlyAdministrator) { Assert-TestVmHostRight }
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
    # The engine runs in Windows PowerShell only. Refuse here, before Reserve.
    if ((Get-LabPsEdition) -ne 'Desktop') { throw 'Run this command in Windows PowerShell 5.1 (powershell.exe). The engine does not run in PowerShell 7.' }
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
    # A click must not pause the window that does the run.
    if (-not $CheckOnly -and (Test-TestVmHostRight)) { Disable-LabQuickEdit }
    if ($Elevated) { $Host.UI.RawUI.WindowTitle = "Invoke-LabTest slot $Slot (do not click inside; it waits for Enter at the end)" }
    $code = Invoke-LabTest -Slot $Slot -ScenarioPath $ScenarioPath -PayloadPath $PayloadPath -OwnerRepo $OwnerRepo -Issue $Issue -ArtifactsRoot $ArtifactsRoot -BuildId $BuildId `
        -ScenarioTimeoutSeconds $ScenarioTimeoutSeconds -ExpiresHours $ExpiresHours -CheckOnly:$CheckOnly -Elevated:$Elevated -RunStamp $RunStamp
} catch {
    Write-Host "Invoke-LabTest: $($_.Exception.Message)" -ForegroundColor Red
    $code = 1
} finally {
    if ($Elevated) { Read-Host 'Press Enter to close this window' | Out-Null }
}
exit $code
