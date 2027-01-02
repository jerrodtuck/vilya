# Stable, secret-free error codes shared by lifecycle and transport. Never serialize arbitrary exceptions.
function New-TestVmFailure([string]$Code) {
    $exception=[InvalidOperationException]::new("TestVm:$Code")
    $exception.Data['TestVmCode']=$Code
    return $exception
}
function Get-TestVmFailureCode($Exception) {
    $allowed=@('OperationTimeout','JobFailed','RemotingFailed','GuestOperationFailed','JobCleanupFailed','GuestScenarioTimeout','MissingGuestExitCode','NetworkSwitchAbsent','NetworkSwitchExternal','NetworkAdapterCount','NetworkInternetReachable','NetworkGuestNotReady','NetworkProbeInvalid')
    while ($Exception) {
        $code=[string]$Exception.Data['TestVmCode']
        if ($code -in $allowed) { return $code }
        $Exception=$Exception.InnerException
    }
    return 'OperationFailed'
}
function Write-TestVmProgress($Evidence,[string]$Path,[string]$Phase) {
    $now=[DateTime]::UtcNow.ToString('o')
    $Evidence.Phase=$Phase
    $Evidence.UpdatedUtc=$now
    $limit=if ($Phase -in @('CredentialPreflight','Readiness')) { $Evidence.Timeouts.Boot } elseif ($Phase -eq 'Scenario') { $Evidence.Timeouts.Scenario } elseif ($Phase -eq 'Finished') { 0 } else { $Evidence.Timeouts.Operation }
    $Evidence.PhaseTimeoutSeconds=$limit
    $Evidence.PhaseDeadlineUtc=if ($limit) { [DateTime]::UtcNow.AddSeconds($limit).ToString('o') } else { $null }
    $Evidence.StageHistory += @{Phase=$Phase;StartedUtc=$now;TimeoutSeconds=$limit;DeadlineUtc=$Evidence.PhaseDeadlineUtc}
    Write-Host ("[{0}] {1}" -f $now,$Phase)
    try { Write-TestVmJournal (Join-Path $Path 'run.json') $Evidence }
    catch {
        $Evidence.ProgressWriteFailed=$true; $Evidence.ExitCode=1; $Evidence.Clean=$false
        if (-not $Evidence.FailureCode) { $Evidence.FailureCode='EvidenceWriteFailed'; $Evidence.FailureStage=$Phase }
        Write-Warning 'Progress evidence could not be persisted; export and cleanup will still be attempted.'
    }
}


function ConvertTo-TestVmSafeDetail($Value) {
    $detail=@{Substage='Other';ExceptionClass='Other';ErrorId='Other'}
    $allowed=@{
        Substage=@('Connect','Scenario','Snapshot','CopyResults','ChildLaunch','ChildProtocol','Network')
        ExceptionClass=@('PSSecurityException','UnauthorizedAccessException','DirectoryNotFoundException','IOException','RuntimeException','ParameterBindingException','CommandNotFoundException','MethodInvocationException')
        ErrorId=@('UnauthorizedAccess','GetContentWriterDirectoryNotFoundError','CommandNotFoundException','ParameterBindingException','PathNotFound','PropertyNotFoundStrict','MethodNotFound','NamedParameterNotFound','ChildExitNonzero','InvalidJson')
    }
    foreach ($key in $allowed.Keys) {
        if ($Value -is [System.Collections.IDictionary]) { $candidate=$Value[$key] }
        elseif ($Value.PSObject.Properties[$key]) { $candidate=$Value.$key }
        else { $candidate=$null }
        if ($candidate -in $allowed[$key]) { $detail[$key]=$candidate }
    }
    $detail
}
function Get-TestVmFailureDetail($Exception) {
    while ($Exception) {
        if ($Exception.Data['TestVmDetail']) { return ConvertTo-TestVmSafeDetail $Exception.Data['TestVmDetail'] }
        $Exception=$Exception.InnerException
    }
    return $null
}
