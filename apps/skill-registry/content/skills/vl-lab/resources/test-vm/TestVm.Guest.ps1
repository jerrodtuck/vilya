[CmdletBinding()]
param([ValidateSet('Library','Scenario','Snapshot')][Alias('Operation')][string]$GuestEntryOperation='Library',
    [ValidateSet('scenario.ps1','continuation.ps1')][Alias('ScenarioFile')][string]$GuestEntryScenarioFile='scenario.ps1',
    [Alias('Root')][string]$GuestEntryRoot, [Alias('TimeoutSeconds')][int]$GuestEntryTimeoutSeconds=60)
# Shared guest-side process observation. Only fixed labels, booleans and numeric metadata leave the guest.
function Write-TestVmGuestJson($Path, $Value) {
    $temporary="$Path.tmp"
    $Value | ConvertTo-Json -Depth 9 | Set-Content -LiteralPath $temporary -Encoding UTF8
    Move-Item -LiteralPath $temporary -Destination $Path -Force
}

function Get-TestVmSafeSnapshot([string]$Root) {
    [pscustomobject]@{ObservedUtc=[DateTime]::UtcNow.ToString('o');Processes=@(Get-Process | Select-Object Id,ProcessName)}
}

function Wait-TestVmGuestProcess {
    param([Parameter(Mandatory)]$Process, [Parameter(Mandatory)][int]$TimeoutSeconds,
        [Parameter(Mandatory)][string]$ProgressPath, [Parameter(Mandatory)][string]$Root,
        [ValidateSet('Scenario','Installer','InstallationValidation')][string]$Stage='Scenario',
        [ValidateRange(1,60)][int]$PollSeconds=5)
    $timer=[Diagnostics.Stopwatch]::StartNew()
    $handle=$Process.Handle # Retain the handle so Windows PowerShell can read ExitCode after exit.
    do {
        $Process.Refresh()
        $finished=$Process.HasExited
        $timedOut=(-not $finished -and $timer.Elapsed.TotalSeconds -ge $TimeoutSeconds)
        $state=if ($finished) { 'Completed' } elseif ($timedOut) { 'Timeout' } else { 'Running' }
        $exitCode=if ($finished) { $Process.WaitForExit(); $Process.ExitCode } else { $null }
        $record=[ordered]@{Stage=$Stage;Status=$state;Pid=$Process.Id;ElapsedSeconds=[math]::Round($timer.Elapsed.TotalSeconds,1);TimeoutSeconds=$TimeoutSeconds;ExitCode=$exitCode;Snapshot=(Get-TestVmSafeSnapshot $Root)}
        Write-TestVmGuestJson $ProgressPath $record
        if ($finished -or $timedOut) { return [pscustomobject]$record }
        $remaining=[math]::Max(1,[math]::Min($PollSeconds*1000,($TimeoutSeconds-$timer.Elapsed.TotalSeconds)*1000))
        $Process.WaitForExit([int]$remaining) | Out-Null
    } while ($true)
    # A timed-out process is retained for final diagnostic export; the selected VM reset policy owns teardown.
}

function Invoke-TestVmGuestScenario {
    param([string]$Root, [int]$TimeoutSeconds,[ValidateSet('scenario.ps1','continuation.ps1')][string]$ScenarioFile='scenario.ps1')
    Write-TestVmGuestJson "$Root\results\scenario-progress.json" @{Stage='Scenario';Status='Launching';ObservedUtc=[DateTime]::UtcNow.ToString('o')}
    # Start without -Wait: retain the direct child handle and enforce our own deadline.
    $arguments="-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Root\$ScenarioFile`" -PayloadPath `"$Root\payload`" -ResultsPath `"$Root\results`" -SecretsPath `"$Root\secrets.clixml`""
    $process=Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput "$Root\results\scenario.log" -RedirectStandardError "$Root\results\scenario-error.log"
    $result=Wait-TestVmGuestProcess -Process $process -TimeoutSeconds $TimeoutSeconds -ProgressPath "$Root\results\scenario-progress.json" -Root $Root -Stage Scenario
    Write-TestVmGuestJson "$Root\results\exit.json" @{ExitCode=$result.ExitCode;Status=$result.Status}
    if ($result.Status -eq 'Timeout') { return [pscustomobject]@{TestVmFailure='GuestScenarioTimeout'} }
    return $result.ExitCode
}


# A dedicated child owns process-scoped policy; machine/user policy is never changed.
if ($GuestEntryOperation -ne 'Library') {
    $ErrorActionPreference='Stop'
    try {
        if ($GuestEntryOperation -eq 'Scenario') { $value=Invoke-TestVmGuestScenario -Root $GuestEntryRoot -TimeoutSeconds $GuestEntryTimeoutSeconds -ScenarioFile $GuestEntryScenarioFile }
        else {
            Write-TestVmGuestJson "$GuestEntryRoot\results\diagnostics-before-cleanup.json" (Get-TestVmSafeSnapshot $GuestEntryRoot)
            $value=@{Diagnostics='Succeeded'}
        }
        $value | ConvertTo-Json -Compress -Depth 9
    } catch {
        $class=$_.Exception.GetType().Name
        if ($class -notin @('PSSecurityException','UnauthorizedAccessException','DirectoryNotFoundException','IOException','RuntimeException','ParameterBindingException','CommandNotFoundException','MethodInvocationException')) { $class='Other' }
        $id=($_.FullyQualifiedErrorId -split ',')[0]
        if ($id -notin @('UnauthorizedAccess','GetContentWriterDirectoryNotFoundError','CommandNotFoundException','ParameterBindingException','PathNotFound','PropertyNotFoundStrict','MethodNotFound','NamedParameterNotFound')) { $id='Other' }
        $failure=@{TestVmFailure='GuestOperationFailed';Substage=$GuestEntryOperation;ExceptionClass=$class;ErrorId=$id}
        try { Write-TestVmGuestJson "$GuestEntryRoot\results\operation-error.json" $failure } catch {}
        $failure | ConvertTo-Json -Compress
    }
}
