# Focused checks for Invoke-LabTest.ps1 and LabTest.Cycle.ps1 (#430), tests L1-L9 and L11-L18.
# Fake engine entries, fake Hyper-V reads and a temporary folder. No VM, no lease file and no elevation.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$script:passed = 0
function Assert($condition, $message) { if (-not $condition) { Write-Host "FAIL $message"; throw $message }; $script:passed++ }
$entryPath = Join-Path $PSScriptRoot 'Invoke-LabTest.ps1'
Assert (Test-Path -LiteralPath $entryPath -PathType Leaf) 'Invoke-LabTest.ps1 exists in the engine folder'

$root = Join-Path $env:TEMP ('vilya-lab-test-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $root | Out-Null
$savedLocalAppData = $env:LOCALAPPDATA
try {
    # Load the entry's functions only, then the real free-space gate. LOCALAPPDATA is redirected below,
    # so no check reads or writes the lab settings of this computer.
    . $entryPath
    . (Join-Path $PSScriptRoot 'TestVm.FreeSpace.ps1')
    . (Join-Path $PSScriptRoot 'TestVm.ArtifactsPath.ps1')
    . (Join-Path $PSScriptRoot 'TestVm.Common.ps1')
    # Placeholder slot settings: the checks name no real lab value.
    $slot01 = [pscustomobject]@{ slot = '01'; vm_id = [guid]::NewGuid().ToString(); vm_name = 'example-vm'; baseline_checkpoint_id = [guid]::NewGuid().ToString(); baseline_checkpoint_name = 'example-baseline'; guest_computer_name = $null }
    $baselineId = $slot01.baseline_checkpoint_id
    # The settings file in the redirected profile. Without -Unchecked it also has the record of a passed slot check.
    function Write-Slots([string]$HostId, [switch]$Unchecked) {
        $copy = [ordered]@{ version = 1; host_id = $HostId; guest_user = 'example-user'; free_space_minimum_gb = @{ reserve = 55; return = 10 }; slots = @($slot01) }
        $path = Get-TestVmLabSettingsPath
        New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
        $copy | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding UTF8
        Remove-Item -LiteralPath (Get-TestVmLabCheckPath $path) -Force -ErrorAction SilentlyContinue
        if (-not $Unchecked) { Write-TestVmLabCheckRecord $path (Read-TestVmLabSettings $path -AnyHost).Sha256 }
    }
    $env:LOCALAPPDATA = Join-Path $root 'localappdata'
    $credentialPath = Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$($slot01.vm_id).bin"
    $scenario = Join-Path $root 'scenario.ps1'; Set-Content -LiteralPath $scenario -Value 'param($PayloadPath,$ResultsPath,$SecretsPath)'
    $payload = Join-Path $root 'payload'; New-Item -ItemType Directory -Path $payload | Out-Null

    # ---------- Fixture state and fakes for each seam ----------
    function Reset-Fixture {
        Write-Slots $env:COMPUTERNAME
        New-Item -ItemType Directory -Path (Split-Path $credentialPath) -Force | Out-Null
        Set-Content -LiteralPath $credentialPath -Value 'fake'
        $script:F = @{
            Calls = New-Object System.Collections.Generic.List[string]; Elevations = New-Object System.Collections.Generic.List[object]
            LeaseError = $null; Admin = $true; Group = $false; DenyOnly = $true; State = 'Available'; Generation = [long]13; Run = 'old'; Token = ('tok' + [guid]::NewGuid().ToString('N'))
            Checkpoints = @([pscustomobject]@{ Name = 'example-parent'; Id = [guid]::NewGuid().ToString() }, [pscustomobject]@{ Name = [string]$slot01.baseline_checkpoint_name; Id = $baselineId })
            FreeBytes = [long](100GB); Export = 'Succeeded'; TestExitCode = 0; Retain = $null; CompleteError = $null; ElevatedCode = 0; SameNameVms = 1; SameNameBaselines = 1; ConnectedAdapters = 0
        }
        $script:runs = Join-Path $root ('runs-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    }
    # The token (#414). The default is an elevated Administrator; Admin = $false is one who is not elevated.
    function Get-TestVmHostToken { [pscustomobject]@{ HyperVAdministrator = $script:F.Group; ElevatedAdministrator = $script:F.Admin; DenyOnlyAdministrator = $script:F.DenyOnly } }
    function Start-LabElevated([string[]]$ArgumentList) { $script:F.Elevations.Add($ArgumentList); $script:F.ElevatedCode }
    function Get-LabVmFacts([guid]$VmId, [guid]$BaselineId) {
        [pscustomobject]@{ Name = [string]$slot01.vm_name; State = 'Running'; ParentId = $baselineId; BaselineName = [string]$slot01.baseline_checkpoint_name; ChainDescendsFromBaseline = $true; Checkpoints = @($script:F.Checkpoints); SameNameVms = $script:F.SameNameVms; SameNameBaselines = $script:F.SameNameBaselines; ConnectedAdapters = $script:F.ConnectedAdapters }
    }
    function Get-TestVmFreeSpace([guid]$VmId) { @([pscustomobject]@{ Volume = 'C:\'; FreeBytes = [long]$script:F.FreeBytes }) }
    function New-TestVmStandardBaselineVerifier([guid]$VmId) { [scriptblock]::Create("# '$(Join-Path $script:LabEngineRoot 'TestVm.BaselineVerifier.ps1')' Slot='01'`r`n`$true") }
    function Get-TestVmCredentialFile($Path, $ExpectedUserName, $VmId) { if (-not (Test-Path -LiteralPath $Path) -or "$(Get-Content -LiteralPath $Path -Raw)" -notmatch 'fake') { throw 'Stored guest credential is unavailable or mismatched.' }; Assert ($ExpectedUserName -ceq 'example-user') 'the guest user comes from the slot settings'; [pscredential]::new($ExpectedUserName, (ConvertTo-SecureString 'fixture' -AsPlainText -Force)) }
    function Invoke-TestVmOperation($Action, $Context, $TimeoutSeconds) {
        Assert ($Context.Token -ceq $script:F.Token) 'Ready receives the grant token'
        $script:F.Calls.Add([string]$Action)
    }
    function Invoke-LabEntry([string]$Name, [hashtable]$Parameters) {
        $F = $script:F; $F.Calls.Add($Name)
        switch ($Name) {
            'Get-TestVmReservation' { if ($F.LeaseError) { throw $F.LeaseError }; [pscustomobject]@{ state = $F.State; generation = $F.Generation; owner_repo = 'jerrodtuck/vilya'; issue = 'test'; run = $F.Run; expires_utc = '2026-12-22T00:00:00Z' } }
            'Reserve-TestVm' { $F.State = 'Reserved'; $F.Generation++; $F.Run = $Parameters.Run; [pscustomobject]@{ ReservationPath = 'fixture-lease'; Token = $F.Token; Generation = $F.Generation } }
            'Checkpoint-TestVm' {
                Assert ($Parameters.Token -ceq $F.Token) 'Checkpoint receives the grant token'
                $F.Checkpoints = @($F.Checkpoints) + [pscustomobject]@{ Name = $Parameters.RunCheckpointName; Id = [guid]::NewGuid().ToString() }
            }
            'Invoke-TestVm' {
                Assert ($Parameters.NamePrefix -ceq $slot01.vm_name -and $Parameters.GuestOnly -and $Parameters.ResetPolicy -eq 'Before') 'Invoke takes the name guard from the slot settings, with GuestOnly and ResetPolicy Before'
                Assert (-not $Parameters.ContainsKey('NetworkRequest')) 'Invoke gets no network request'
                Assert-TestVmNameAllowed $Parameters.VmName $Parameters.NamePrefix
                Assert ($Parameters.Credential.UserName -ceq 'example-user') 'Invoke receives the credential of the slot settings user'
                New-Item -ItemType Directory -Path (Join-Path $Parameters.ArtifactsPath 'results') -Force | Out-Null
                [pscustomobject]@{ RunId = 'fixturerun'; TestExitCode = $F.TestExitCode; ExitCode = $(if ($F.TestExitCode) { 1 } else { 0 }); Export = $F.Export; Cleanup = 'Succeeded'; Clean = $true }
            }
            'Complete-TestVmReservation' {
                if ($F.CompleteError) { throw $F.CompleteError }
                $artifacts = $Parameters.Context.ArtifactsPath
                @{ Passed = $true } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $artifacts 'baseline-verification-20261222T000000000Z.json')
                $runName = $F.Run
                $disposition = if ($F.Retain) { 'Retained' } else { 'Removed' }
                $reason = if ($F.Retain) { $F.Retain } else { 'Removed' }
                if ($F.Retain -ne 'NoReceipt') {
                    @{ schema = 1; completed = $true; outcomes = @(@{ name = $runName; disposition = $disposition; reason = $reason }) } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $artifacts 'run-checkpoint-removal-20261222T000000000Z.json')
                }
                if (-not $F.Retain) { $F.Checkpoints = @($F.Checkpoints | Where-Object { $_.Name -cne $runName }) }
                $F.State = 'Available'
            }
            default { throw "Unexpected entry $Name" }
        }
    }
    function Invoke-Lab([hashtable]$Extra = @{}) {
        $p = @{ Slot = '01'; ScenarioPath = $scenario; PayloadPath = $payload; OwnerRepo = 'jerrodtuck/vilya'; Issue = 'test'; ArtifactsRoot = $script:runs; BuildId = 'lab-test'
            ScenarioTimeoutSeconds = 1800; ExpiresHours = 2; RunStamp = '20261222T000000Z' }
        foreach ($k in $Extra.Keys) { $p[$k] = $Extra[$k] }
        $script:code = $null
        $script:out = (& { $script:code = Invoke-LabTest @p } 6>&1 | Out-String -Width 8192)
        $script:code
    }
    function Get-Mutations { @($script:F.Calls | Where-Object { $_ -ne 'Get-TestVmReservation' }) }
    function Get-Summary { Get-Content -LiteralPath (Join-Path $script:runs '01-20261222T000000Z\summary.json') -Raw | ConvertFrom-Json }
    $allTokens = New-Object System.Collections.Generic.List[string]
    $allOutput = New-Object System.Collections.Generic.List[string]
    function Save-TokenEvidence { $allTokens.Add($script:F.Token); $allOutput.Add($script:out) }

    # L1 A full pass: Reserve, Checkpoint, Ready, Invoke, Complete, in that order. Exit code 0.
    Reset-Fixture
    $code = Invoke-Lab
    Assert ($code -eq 0) "L1 exit code 0 (got $code)"
    Assert ((Get-Mutations) -join ',' -ceq 'Reserve-TestVm,Checkpoint-TestVm,Ready,Invoke-TestVm,Complete-TestVmReservation') "L1 call order (got $((Get-Mutations) -join ','))"
    Assert ((Get-Summary).Outcome -eq 'passed' -and (Get-Summary).FinalLeaseState -eq 'Available') 'L1 summary: passed, lease Available'
    Assert ($script:F.Generation -eq 14) 'L1 lease generation is the old generation plus 1'
    Save-TokenEvidence
    Write-Host 'PASS L1 full pass in order, exit code 0'

    # L2 The return removed the run checkpoint: the run passes. A retained one passes only with a recorded reason.
    Assert ((Get-Summary).RunCheckpoint -eq 'Removed') 'L2 summary records the run checkpoint as Removed'
    Assert (-not @($script:F.Checkpoints | Where-Object { $_.Name -like 'test-01-run-*' }).Count) 'L2 the run checkpoint is gone'
    Reset-Fixture; $script:F.Retain = 'HasChild'
    $code = Invoke-Lab
    Assert ($code -eq 0 -and (Get-Summary).RunCheckpoint -eq 'Retained: HasChild') "L2 a retained run checkpoint with a recorded reason passes (got $code)"
    Save-TokenEvidence
    Reset-Fixture; $script:F.Retain = 'NoReceipt'
    $code = Invoke-Lab
    Assert ($code -eq 1 -and $script:out -match 'The run checkpoint is still present and the return did not record it as Retained') "L2 an unrecorded leftover run checkpoint stops the run (got $code)"
    Save-TokenEvidence
    Write-Host 'PASS L2 the removed run checkpoint passes; retained needs a recorded reason'

    # L3 The scenario exits with 3: Complete still runs. Exit code 2.
    Reset-Fixture; $script:F.TestExitCode = 3
    $code = Invoke-Lab
    Assert ($code -eq 2) "L3 exit code 2 (got $code)"
    Assert ((Get-Mutations) -contains 'Complete-TestVmReservation') 'L3 Complete runs after a failed scenario'
    Assert ((Get-Summary).Outcome -eq 'returned-scenario-failed' -and (Get-Summary).TestExitCode -eq 3) 'L3 summary records the failed scenario'
    Save-TokenEvidence
    Write-Host 'PASS L3 a failed scenario still gets the checked return, exit code 2'

    # L4 Invoke gives no export: Complete does not run. Exit code 1, and the output names the stage.
    Reset-Fixture; $script:F.Export = 'Failed'
    $code = Invoke-Lab
    Assert ($code -eq 1) "L4 exit code 1 (got $code)"
    Assert (-not ((Get-Mutations) -contains 'Complete-TestVmReservation')) 'L4 Complete does not run without an export'
    Assert ($script:out -match 'Stopped at Invoke: Invoke did not export its result \(Export=Failed\)') 'L4 output names the stage and the reason'
    Assert ($script:out -match 'Lease: Reserved' -and $script:out -match 'https://github\.com/jerrodtuck/vilya/blob/master/docs/lab/RUNBOOK\.md, section "A stuck slot"') 'L4 output prints the lease state and the full runbook address'
    Save-TokenEvidence
    Write-Host 'PASS L4 no export stops before Complete, exit code 1'

    # L5 Each start-check failure stops before Reserve, with its own message.
    $cases = @(
        @{ Name = 'lease not Available'; Setup = { $script:F.State = 'Blocked' }; Message = 'Lease is Blocked; it must be Available\.' },
        @{ Name = 'absent credential file'; Setup = { Remove-Item -LiteralPath $credentialPath }; Message = 'Stored guest credential is unavailable or mismatched\.' },
        @{ Name = 'unusable credential file'; Setup = { Set-Content -LiteralPath $credentialPath -Value 'stale' }; Message = 'Stored guest credential is unavailable or mismatched\.' },
        @{ Name = 'connected adapter'; Setup = { $script:F.ConnectedAdapters = 1 }; Message = 'A network adapter of the VM or of the baseline checkpoint is connected' },
        @{ Name = 'second VM of that name'; Setup = { $script:F.SameNameVms = 2 }; Message = 'Another VM has the same name' },
        @{ Name = 'second checkpoint of the baseline name'; Setup = { $script:F.SameNameBaselines = 2 }; Message = 'Another checkpoint of the VM has the baseline name' }
    )
    foreach ($case in $cases) {
        Reset-Fixture; & $case.Setup
        $code = Invoke-Lab
        Assert ($code -eq 1) "L5 $($case.Name): exit code 1 (got $code)"
        Assert (-not ((Get-Mutations) -contains 'Reserve-TestVm')) "L5 $($case.Name): no Reserve"
        Assert ($script:out -match $case.Message) "L5 $($case.Name): its own message"
        Assert ($script:out -match 'Start check failed\. Nothing was changed\.') "L5 $($case.Name): nothing was changed"
    }
    # A verifier that names another engine stops before Reserve too, and no -Slot stops before anything.
    Reset-Fixture
    function New-TestVmStandardBaselineVerifier([guid]$VmId) { [scriptblock]::Create('$true') }
    $code = Invoke-Lab
    Assert ($code -eq 1 -and $script:out -match 'The verifier does not name this engine and slot\.' -and -not ((Get-Mutations) -contains 'Reserve-TestVm')) "L5 another verifier: no Reserve (got $code)"
    function New-TestVmStandardBaselineVerifier([guid]$VmId) { [scriptblock]::Create("# '$(Join-Path $script:LabEngineRoot 'TestVm.BaselineVerifier.ps1')' Slot='01'`r`n`$true") }
    Reset-Fixture
    $refused = $null; try { $null = Invoke-Lab @{ Slot = '' } } catch { $refused = $_.Exception.Message }
    Assert ($refused -match '^Give -Slot' -and $script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0) "L5 no -Slot: nothing runs (got '$refused')"
    Write-Host 'PASS L5 each start-check failure stops before Reserve'

    # L6 -CheckOnly calls no entry that changes state and asks for no elevation. It writes no evidence folder.
    Reset-Fixture; $script:F.Admin = $false
    $code = Invoke-Lab @{ CheckOnly = $true; ScenarioPath = $null; PayloadPath = $null }
    Assert ($code -eq 0 -and $script:out -match 'Start check passed\. The next run would be generation 14\.') "L6 check passes (got $code)"
    Assert (@(Get-Mutations).Count -eq 0 -and $script:F.Elevations.Count -eq 0) "L6 no state change and no elevation (calls: $($script:F.Calls -join ','))"
    Assert (-not (Test-Path -LiteralPath $script:runs)) 'L6 no evidence folder'
    Assert ($script:out -match 'Lease: Available, generation 13\.' -and $script:out -match 'checkpoint: example-baseline' -and $script:out -match 'Baseline checkpoint that the slot settings name: example-baseline\.') 'L6 prints the lease state, the checkpoint list and the baseline name'
    Reset-Fixture; $script:F.Admin = $false; $script:F.State = 'Reserved'
    $code = Invoke-Lab @{ CheckOnly = $true }
    Assert ($code -eq 1 -and $script:out -match 'Lease is Reserved; it must be Available\.') 'L6 a failed check exits 1 with its message'
    # The one UAC prompt: a run from a window that is not elevated relaunches itself once and runs nothing in-process.
    Reset-Fixture; $script:F.Admin = $false; $script:F.ElevatedCode = 2
    $code = Invoke-Lab
    Assert ($code -eq 2 -and $script:F.Elevations.Count -eq 1 -and $script:F.Calls.Count -eq 0) "L6 one elevation request, no in-process engine call, child exit code returned (got $code)"
    $argText = $script:F.Elevations[0] -join ' '
    Assert ($argText -match '-Elevated' -and $argText -match '-RunStamp 20261222T000000Z' -and $argText -match [regex]::Escape($entryPath)) 'L6 the relaunch passes -Elevated, the run stamp and this entry'
    Write-Host 'PASS L6 -CheckOnly is read-only; a normal window asks for one elevation'

    # L19 A member of Hyper-V Administrators runs in the same window, with no UAC prompt (#414). A deny-only group and
    # an account with neither right are refused, and nothing runs.
    Reset-Fixture; $script:F.Admin = $false; $script:F.Group = $true; $script:F.DenyOnly = $false
    $code = Invoke-Lab
    Assert ($code -eq 0 -and $script:F.Elevations.Count -eq 0) "L19 group member: no elevation, exit code 0 (got $code)"
    Assert ((Get-Mutations) -join ',' -ceq 'Reserve-TestVm,Checkpoint-TestVm,Ready,Invoke-TestVm,Complete-TestVmReservation') 'L19 group member: the whole cycle runs in this window'
    Reset-Fixture; $script:F.Admin = $false; $script:F.DenyOnly = $false
    $refused = $null; try { $null = Invoke-Lab } catch { $refused = $_.Exception.Message }
    Assert ($refused -match 'member of the Hyper-V Administrators group') "L19 neither right: the refusal names the group (got '$refused')"
    Assert ($script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0) 'L19 neither right: nothing runs'
    Write-Host 'PASS L19 the host right needs no UAC prompt; no right is refused'

    # L20 A check during another run: the engine lock is held. The message says so, gives no elevation advice and keeps exit code 1.
    $held = 'VM is reserved by another process (possibly another repository).'
    Assert ((Get-Content -LiteralPath (Join-Path $PSScriptRoot 'TestVm.Runner.ps1') -Raw).Contains($held)) 'L20 prior: this is the engine message of a held VM lock'
    Reset-Fixture; $script:F.LeaseError = $held
    $code = Invoke-Lab @{ CheckOnly = $true }
    Assert ($code -eq 1 -and $script:out -match 'A run is in progress: another process holds this VM, so the lease was not read\. Check again after it ends\.') "L20 held lock (got $code)"
    Assert ($script:out -notmatch 'elevated window') 'L20 no elevation advice for a held lock'
    Reset-Fixture; $script:F.LeaseError = 'fixture read failure'
    $code = Invoke-Lab @{ CheckOnly = $true }
    Assert ($code -eq 1 -and $script:out -match 'The lease status could not be read \(fixture read failure\)') 'L20 another failure keeps its message'
    Write-Host 'PASS L20 a check during a run says that a run is in progress'

    # L21 A caller with the right in PowerShell 7 is refused before Reserve: the engine runs in Windows PowerShell only.
    Reset-Fixture
    function Get-LabPsEdition { 'Core' }
    try { $refused = $null; try { $null = Invoke-Lab } catch { $refused = $_.Exception.Message } } finally { function Get-LabPsEdition { 'Desktop' } }
    Assert ($refused -match '^Run this command in Windows PowerShell 5\.1' -and $script:F.Calls.Count -eq 0) "L21 refusal before any engine call (got '$refused')"
    Write-Host 'PASS L21 PowerShell 7 is refused before the reservation'

    # L7 A unique token from the fake Reserve is in no evidence file and not in the output, also when an error message holds it.
    Reset-Fixture; $script:F.CompleteError = "fixture failure $($script:F.Token)"
    $code = Invoke-Lab
    Assert ($code -eq 1 -and $script:out -match 'Stopped at Complete') 'L7 a failure at Complete stops the run'
    Save-TokenEvidence
    $files = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.FullName -like '*\runs-*' })
    Assert ($files.Count -ge 6) "L7 evidence files exist to scan ($($files.Count))"
    foreach ($t in $allTokens) {
        foreach ($f in $files) { Assert (-not ([IO.File]::ReadAllText($f.FullName).Contains($t))) "L7 token absent from $($f.Name)" }
        foreach ($o in $allOutput) { Assert (-not $o.Contains($t)) 'L7 token absent from the output' }
    }
    Assert ((Get-Content -LiteralPath (Join-Path $script:runs '01-20261222T000000Z\summary.json') -Raw).Contains('[REDACTED-TOKEN]')) 'L7 the failure message is redacted'
    Write-Host 'PASS L7 the token is in no evidence file and no output'

    # L8 The script text has no user drive path and no direct read of the engine state folder.
    $text = (Get-Content -LiteralPath $entryPath -Raw) + (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'LabTest.Cycle.ps1') -Raw)
    Assert ($text -notmatch '[A-Za-z]:\\Users\\') 'L8 no user drive path'
    Assert ($text -notmatch 'NaryaTestVm' -and $text -notmatch '\.lease\.json' -and $text -notmatch 'Get-TestVmStateRoot') 'L8 no direct read of the state folder or a lease file'
    Assert ($text -match '\$PSScriptRoot' -and $text -notmatch 'Vilya\\Lab\\runs') 'L8 the engine comes from $PSScriptRoot; no run folder in the user profile'
    Assert ($text -notmatch '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' -and $text -notmatch '(?i)lab-slots') 'L8 no ID and no settings file of its own: the engine reader gives the lab values'
    Write-Host 'PASS L8 no user path, no lab value and no direct state read'

    # L9 The start check uses the engine free-space minimum from the lab settings, not a number of its own.
    $minimum = 55.0
    Reset-Fixture; $script:F.FreeBytes = [long](($minimum - 5) * 1GB)
    $code = Invoke-Lab
    Assert ($code -eq 1 -and -not ((Get-Mutations) -contains 'Reserve-TestVm')) 'L9 free space under the minimum stops before Reserve'
    $expectedRefusal = [string]::Format([Globalization.CultureInfo]::InvariantCulture, 'Free-space gate (Reserve) refused: volume C:\ has {0:0.00} GB free; the minimum is {1:0.00} GB (lab-slots.json).', ($minimum - 5), $minimum)
    Assert ($script:out.Contains($expectedRefusal)) 'L9 the refusal is the engine message with the minimum of the lab settings'
    Reset-Fixture; $script:F.FreeBytes = [long](($minimum + 1) * 1GB)
    Assert ((Invoke-Lab) -eq 0) 'L9 free space over the minimum passes'
    Assert ($text -match 'Assert-TestVmFreeSpace -VmId' -and $text -notmatch '(?i)minFree|\d+\s*GB\b') 'L9 the script calls the engine gate and holds no GB number'
    Write-Host 'PASS L9 the engine free-space minimum applies'

    # L11 (consult note 4) A scenario time limit above 3000 seconds is refused before anything runs, with the 60-minute reason.
    Reset-Fixture
    $refused = $null
    try { $null = Invoke-Lab @{ ScenarioTimeoutSeconds = 3001 } } catch { $refused = $_.Exception.Message }
    Assert ($refused -match 'ScenarioTimeoutSeconds must be from 60 to 3000\. A guest with an evaluation image shuts down about 60 minutes after boot\.') "L11 refusal message (got '$refused')"
    Assert ($script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0) 'L11 nothing runs'
    Write-Host 'PASS L11 a scenario time limit above 3000 seconds is refused'

    # L12 Without -ArtifactsRoot the run files go in local\lab of the main clone, also from a worktree (#435).
    $main = Join-Path $root 'm'; $tree = Join-Path $root 'w'; $plain = Join-Path $root 'p'
    New-Item -ItemType Directory -Path $main, $plain | Out-Null
    $ErrorActionPreference = 'Continue'
    & git -C $main init -q
    & git -C $main -c user.name=lab-test -c user.email=lab-test@example.invalid -c commit.gpgsign=false commit -q --allow-empty -m fixture
    & git -C $main worktree add -q --detach $tree 2>$null
    $ErrorActionPreference = 'Stop'
    Assert (Test-Path -LiteralPath (Join-Path $tree '.git') -PathType Leaf) 'L12 prior: the fixture worktree exists'
    $expected = Join-Path (Get-Item -LiteralPath $main).FullName 'local\lab'
    foreach ($from in $main, $tree) {
        Reset-Fixture
        if (Test-Path -LiteralPath $expected) { Remove-Item -LiteralPath $expected -Recurse -Force }
        Push-Location -LiteralPath $from
        try { $code = Invoke-Lab @{ ArtifactsRoot = $null } } finally { Pop-Location }
        Assert ($code -eq 0) "L12 from $(Split-Path $from -Leaf): exit code 0 (got $code)"
        Assert (Test-Path -LiteralPath (Join-Path $expected '01-20261222T000000Z\summary.json')) "L12 from $(Split-Path $from -Leaf): the run folder is in local\lab of the main clone"
        Assert (-not (Test-Path -LiteralPath (Join-Path $tree 'local'))) 'L12 nothing is written in the worktree'
    }
    # The one UAC relaunch gets the resolved folder, because an elevated window starts in another folder.
    Reset-Fixture; $script:F.Admin = $false
    Push-Location -LiteralPath $tree
    try { $null = Invoke-Lab @{ ArtifactsRoot = $null } } finally { Pop-Location }
    Assert (($script:F.Elevations[0] -join ' ').Contains("-ArtifactsRoot `"$expected`"")) 'L12 the relaunch passes the main clone folder'
    # A relative -ArtifactsRoot is under the PowerShell location.
    Reset-Fixture
    Push-Location -LiteralPath $plain
    try { $code = Invoke-Lab @{ ArtifactsRoot = 'rel' } } finally { Pop-Location }
    Assert ($code -eq 0 -and (Test-Path -LiteralPath (Join-Path $plain 'rel\01-20261222T000000Z\summary.json'))) "L12 a relative root is under the current location (got $code)"
    # The Repo config row "Local folder" names another folder.
    $configDir = Join-Path $main 'docs\project-tracking'; New-Item -ItemType Directory -Path $configDir -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $configDir 'GITHUB-PROJECTS.md') -Value '| **Local folder** | `keep/` | optional |' -Encoding UTF8
    Assert ((Get-LabRunsRoot $tree) -ieq (Join-Path (Get-Item -LiteralPath $main).FullName 'keep\lab')) 'L12 the Local folder row is used'
    Set-Content -LiteralPath (Join-Path $configDir 'GITHUB-PROJECTS.md') -Value '| **Local folder** | `../out/` | optional |' -Encoding UTF8
    $refused = $null; try { $null = Get-LabRunsRoot $main } catch { $refused = $_.Exception.Message }
    Assert ($refused -match 'The Local folder row leaves the main clone') 'L12 a row that leaves the main clone is refused'
    # Outside a repository there is no main clone: stop before anything runs.
    Reset-Fixture
    $refused = $null
    Push-Location -LiteralPath $plain
    try { $null = Invoke-Lab @{ ArtifactsRoot = $null } } catch { $refused = $_.Exception.Message } finally { Pop-Location }
    Assert ($refused -match 'no main clone was found .* Run this from the main clone, or give -ArtifactsRoot\.') "L12 refusal outside a repository (got '$refused')"
    Assert ($script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0) 'L12 nothing runs'
    Write-Host 'PASS L12 run files go in local\lab of the main clone'

    # L13 A run folder over the engine's artifacts path limit is refused before Reserve and before the UAC prompt.
    foreach ($admin in $true, $false) {
        Reset-Fixture; $script:F.Admin = $admin
        $script:runs = Join-Path $root ('long-' + ('x' * 140))
        $refused = $null; try { $null = Invoke-Lab } catch { $refused = $_.Exception.Message }
        Assert ($refused -match '^Artifacts path refused: length \d+ is more than the limit 148') "L13 admin=$admin refusal is the engine message (got '$refused')"
        Assert ($script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0) "L13 admin=$admin nothing runs"
    }
    Write-Host 'PASS L13 a too-long run folder is refused before the reservation'

    # L14 The engine's input refusals happen before Reserve and before the UAC prompt.
    $textScenario = Join-Path $root 'scenario.txt'; Set-Content -LiteralPath $textScenario -Value 'x'
    $linked = Join-Path $root 'linked'; New-Item -ItemType Directory -Path $linked | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $linked 'j') -Target $payload | Out-Null
    $inputCases = @(
        @{ Name = 'not a script'; Extra = @{ ScenarioPath = $textScenario }; Message = 'Scenario must be a PowerShell script\.' },
        @{ Name = 'reparse point'; Extra = @{ PayloadPath = $linked }; Message = 'Reparse points are not accepted in scenario/payload\.' },
        @{ Name = 'run folder in the payload'; Extra = @{ PayloadPath = $root }; Message = 'The run folder must be outside the payload folder\.' }
    )
    foreach ($case in $inputCases) {
        Reset-Fixture; $script:F.Admin = $false
        if ($case.Name -eq 'run folder in the payload') { Remove-Item -LiteralPath (Join-Path $linked 'j') -Force -Recurse -ErrorAction SilentlyContinue }
        $refused = $null; try { $null = Invoke-Lab $case.Extra } catch { $refused = $_.Exception.Message }
        Assert ($refused -match $case.Message) "L14 $($case.Name): its own message (got '$refused')"
        Assert ($script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0) "L14 $($case.Name): nothing runs"
    }
    Write-Host 'PASS L14 a refused input stops before the reservation'

    # L15 No scenario exit code is an engine failure: the slot is returned and the run stops, exit code 1.
    Reset-Fixture; $script:F.TestExitCode = $null
    $code = Invoke-Lab
    Assert ($code -eq 1 -and (Get-Mutations) -contains 'Complete-TestVmReservation') "L15 the checked return runs, exit code 1 (got $code)"
    Assert ((Get-Summary).Outcome -eq 'stopped' -and (Get-Summary).StoppedAt -eq 'Invoke' -and (Get-Summary).FinalLeaseState -eq 'Available') 'L15 summary: stopped at Invoke, lease Available'
    Assert ($script:out -match 'The scenario gave no exit code\.' -and $script:out -notmatch 'section "A stuck slot"') 'L15 its own message, and no stuck-slot help'
    Write-Host 'PASS L15 a run without a scenario exit code is not a failed scenario'

    # L16 An engine folder with an apostrophe: the verifier text doubles it, and the check still matches.
    Reset-Fixture
    $savedEngine = $script:LabEngineRoot; $script:LabEngineRoot = Join-Path $root "o'neil"
    function New-TestVmStandardBaselineVerifier([guid]$VmId) { [scriptblock]::Create("# '$((Join-Path $script:LabEngineRoot 'TestVm.BaselineVerifier.ps1').Replace("'", "''"))' Slot='01'`r`n`$true") }
    try { $code = Invoke-Lab } finally { $script:LabEngineRoot = $savedEngine }
    Assert ($code -eq 0) "L16 exit code 0 (got $code)"
    Write-Host 'PASS L16 an apostrophe in the engine folder does not stop the run'

    # L17 A settings file that did not pass the slot check stops new work before Reserve and before the UAC prompt (#500).
    $gate = 'are not the file that last passed the slot check on this computer\. Run the read-only slot check'
    $settingsCases = @(
        @{ Name = 'changed after the check'; Setup = { Add-Content -LiteralPath (Get-TestVmLabSettingsPath) -Value ' ' }; Message = $gate },
        @{ Name = 'never checked'; Setup = { Write-Slots $env:COMPUTERNAME -Unchecked }; Message = $gate },
        @{ Name = 'other computer'; Setup = { Write-Slots 'OTHER-HOST' }; Message = 'names host OTHER-HOST; this host is ' },
        @{ Name = 'absent'; Setup = { Remove-Item -LiteralPath (Get-TestVmLabSettingsPath) }; Message = 'No lab settings file at ' }
    )
    foreach ($case in $settingsCases) {
        foreach ($admin in $true, $false) {
            Reset-Fixture; $script:F.Admin = $admin; & $case.Setup
            $refused = $null; try { $null = Invoke-Lab } catch { $refused = $_.Exception.Message }
            Assert ($refused -match $case.Message) "L17 $($case.Name) admin=$admin refusal (got '$refused')"
            Assert ($script:F.Calls.Count -eq 0 -and $script:F.Elevations.Count -eq 0 -and -not (Test-Path -LiteralPath $script:runs)) "L17 $($case.Name) admin=$admin nothing runs"
        }
    }
    # -CheckOnly reports the same gate as a problem and changes no file.
    Reset-Fixture; $script:F.Admin = $false; Write-Slots $env:COMPUTERNAME -Unchecked
    $before = (Get-FileHash -LiteralPath (Get-TestVmLabSettingsPath)).Hash
    $code = Invoke-Lab @{ CheckOnly = $true }
    Assert ($code -eq 1 -and $script:out -match "  - Lab settings .* $gate" -and $script:out -match 'Start check failed\.') "L17 -CheckOnly reports the problem (got $code)"
    Assert (@(Get-Mutations).Count -eq 0 -and $script:F.Elevations.Count -eq 0) 'L17 -CheckOnly changes nothing'
    Assert ((Get-FileHash -LiteralPath (Get-TestVmLabSettingsPath)).Hash -eq $before -and -not (Test-Path -LiteralPath (Get-TestVmLabCheckPath (Get-TestVmLabSettingsPath)))) 'L17 -CheckOnly writes no settings file and no check record'
    Write-Host 'PASS L17 a settings file that did not pass the slot check stops new work'

    # L18 The engine of a second checkout reads the same settings file and the same check record. The real entry runs
    # as its own process; without -ScenarioPath it stops before any engine entry, Hyper-V read or UAC prompt.
    $second = Join-Path $root 'c2'; New-Item -ItemType Directory -Path $second | Out-Null
    Copy-Item -Path (Join-Path $PSScriptRoot '*.ps1') -Destination $second
    $psHost = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    foreach ($checked in $false, $true) {
        Write-Slots $env:COMPUTERNAME -Unchecked:(-not $checked)
        foreach ($folder in $PSScriptRoot, $second) {
            $text2 = (& $psHost -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $folder 'Invoke-LabTest.ps1') -Slot 01 | Out-String -Width 8192)
            $expectedText = if ($checked) { 'ScenarioPath must name an existing scenario file\.' } else { [regex]::Escape((Get-Item -LiteralPath (Get-TestVmLabSettingsPath)).FullName) + ' ' + $gate }
            Assert ($LASTEXITCODE -eq 1 -and $text2 -match $expectedText) "L18 checked=$checked engine $(Split-Path $folder -Leaf) (got '$text2')"
        }
    }
    Write-Host 'PASS L18 two engine folders read the same settings file and check record'

    Write-Host "Test-TestVmLabTest: all checks passed ($script:passed assertions)."
} finally {
    $env:LOCALAPPDATA = $savedLocalAppData
    $full = [IO.Path]::GetFullPath($root); $temp = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') + '\'
    if ($full.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-lab-test-*') { Remove-Item -LiteralPath $full -Recurse -Force }
}
