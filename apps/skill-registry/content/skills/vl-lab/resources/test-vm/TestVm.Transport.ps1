# Supported direct entry owns one transition lock. Runner/return use the internal already-locked seam.
function Invoke-TestVmOperation {
    param([string]$Action,[hashtable]$Context,[int]$TimeoutSeconds)
    if($Action -eq 'Inspect'){return Invoke-TestVmOperationLocked $Action $Context $TimeoutSeconds}
    $m=Enter-TestVmLock $Context.VmId
    try {Invoke-TestVmOperationLocked $Action $Context $TimeoutSeconds} finally {$m.ReleaseMutex();$m.Dispose()}
}
. "$PSScriptRoot\TestVm.Progress.ps1"
# Windows PowerShell 5.1 boundary: all Hyper-V/PS Direct calls run in bounded jobs.
# vilya-size-exception: the Hyper-V job is one script block that runs in a separate process and shares one
# error boundary. #436 added one action group to its switch; the network code itself is in TestVm.Network.ps1.
function Invoke-TestVmOperationLocked {
    param([string]$Action, [hashtable]$Context, [int]$TimeoutSeconds)
    # Inspect and ListCheckpoints only read; they need no grant.
    if ($Action -notin @('Inspect','ListCheckpoints')) {
        $grant=Assert-TestVmGrant $Context.VmId $Context.ReservationPath $Context.Token $Context.Generation $Context.CheckpointId -ReturnOperation:($Context.ContainsKey('ReturnOnly') -and $Context.ReturnOnly -and $Action -in @('Export','Restore','Ready','RemoveRunCheckpoint','DisconnectNetwork'))
        if ($Action -eq 'ConnectNetwork') {
            # Only a connection that the lease records, and only before a return (#436).
            if ($grant.state -ne 'Reserved' -or -not $grant.PSObject.Properties['network_connected'] -or [string]$grant.network_connected.switch_name -cne [string]$Context.SwitchName) { throw 'The network connection is not recorded by this run.' }
        }
        if ($Action -eq 'RemoveRunCheckpoint') {
            # Only inside a checked return, and only a checkpoint that this run's lease records.
            if (-not ($Context.ContainsKey('ReturnOnly') -and $Context.ReturnOnly) -or $grant.state -ne 'Returning') { throw 'Run checkpoint removal runs only inside a checked return.' }
            if (@(Get-TestVmRunCheckpointRecord $grant | Where-Object {[guid]$_.id -eq [guid]$Context.RunCheckpointId -and [string]$_.name -ceq [string]$Context.RunCheckpointName}).Count -ne 1) { throw 'Checkpoint is not recorded by this run.' }
        }
    }
    # The removal job runs the same reviewed function that the tests exercise (TestVm.RunCheckpoint.ps1).
    $removalSource=if($Action -eq 'RemoveRunCheckpoint'){'function Invoke-TestVmRunCheckpointRemovalCore {'+${function:Invoke-TestVmRunCheckpointRemovalCore}.ToString()+'}'}else{''}
    $networkSource=if($Action -like '*Network'){@('Invoke-TestVmNetworkCore','Get-TestVmNetworkProbe'|ForEach-Object {"function $_ {"+(Get-Command $_ -CommandType Function).ScriptBlock.ToString()+'}'}) -join "`n"}else{''}
    $job = Start-Job -ArgumentList $Action,$Context,$TimeoutSeconds,$removalSource,$networkSource -ScriptBlock {
        param($action, $c, $timeoutSeconds, $removalSource, $networkSource)
        $ErrorActionPreference = 'Stop'
        $session = $null
        $substage='Connect'
        try {
            Import-Module Hyper-V -ErrorAction Stop
            if ($action -eq 'Inspect') {
                $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
                if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Elevation required.' }
                foreach ($command in @('Get-VM','Get-VMSnapshot','Stop-VM','Start-VM','Restore-VMSnapshot','New-PSSession','Copy-Item')) { Get-Command $command -ErrorAction Stop | Out-Null }
                $vm = @(Get-VM | Where-Object { $_.Name -ceq $c.VmName })
                if ($vm.Count -ne 1) { throw 'Exact VM not found.' }
                $snap = @(Get-VMSnapshot -VM $vm[0] | Where-Object { $_.Name -ceq $c.CheckpointName })
                if ($snap.Count -ne 1) { throw 'Expected one exact checkpoint.' }
                return @{Name=$vm[0].Name; Id=$vm[0].Id; CheckpointId=$snap[0].Id;State=[string]$vm[0].State}
            }
            if ($action -eq 'ListCheckpoints') {
                # Read-only (#429): the VM with this exact ID and each of its checkpoints. It changes nothing.
                $vm = Get-VM -Id $c.VmId
                $checkpoints = @(Get-VMSnapshot -VM $vm | ForEach-Object { @{Id=[string]$_.Id; Name=[string]$_.Name; ParentSnapshotId=[string]$_.ParentSnapshotId; Disks=@($_.HardDrives | ForEach-Object { [string]$_.Path } | Where-Object { $_ })} })
                return @{Id=[string]$vm.Id; Name=[string]$vm.Name; State=[string]$vm.State; ParentSnapshotId=[string]$vm.ParentSnapshotId; Checkpoints=$checkpoints}
            }
            $vm = Get-VM -Id $c.VmId
            if ($vm.Name -cne $c.VmName) { throw 'VM renamed.' }
            if ($action -eq 'Restore') {
                $snap = @(Get-VMSnapshot -VM $vm | Where-Object { $_.Id -eq $c.CheckpointId -and $_.Name -ceq $c.CheckpointName })
                if ($snap.Count -ne 1) { throw 'Baseline changed.' }
                if ($vm.State -ne 'Off') { Stop-VM -VM $vm -TurnOff -Force }
                Restore-VMSnapshot -VMSnapshot $snap[0] -Confirm:$false
                return
            }
            if ($action -eq 'RemoveRunCheckpoint') {
                # Only this run's recorded checkpoint, after the verified restore (#424). Every check runs again here.
                $substage='RunCheckpointRemoval'
                . ([scriptblock]::Create($removalSource))
                return (Invoke-TestVmRunCheckpointRemovalCore -VmId $c.VmId -VmName $c.VmName -BaselineCheckpointId $c.CheckpointId -RunCheckpointId $c.RunCheckpointId -RunCheckpointName $c.RunCheckpointName -RecordedDisks ([string[]]@($c['RunCheckpointDisks'] | Where-Object {$_})) -WaitSeconds ([math]::Max(1,$timeoutSeconds-5)))
            }
            if ($action -in @('InspectNetwork','ConnectNetwork','DisconnectNetwork')) {
                $substage='Network'
                . ([scriptblock]::Create($networkSource))
                return (Invoke-TestVmNetworkCore -Action $action -VmId $c.VmId -VmName $c.VmName -SwitchName ([string]$c['SwitchName']))
            }
            if ($action -eq 'Preflight' -and $vm.State -ne 'Running') { throw 'Start the designated guest before credential preflight.' }
            if ($action -eq 'Ready' -and $vm.State -ne 'Running') { Start-VM -VM $vm }
            do {
                try { $session = New-PSSession -VMId $c.VmId -Credential $c.Credential -ErrorAction Stop }
                catch { if ($action -ne 'Ready') { throw 'TestVmRemotingFailed' }; Start-Sleep -Seconds 2 }
            } until ($session)
            switch ($action) {
                'Preflight' {
                    Invoke-Command -Session $session -ScriptBlock {
                        $p = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
                        if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Guest admin required.' }
                        if (-not (Test-Path "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe")) { throw 'Guest PowerShell unavailable.' }
                    }
                }
                'Ready' { Invoke-Command -Session $session -ScriptBlock { $true } }
                'Stage' {
                    Invoke-Command -Session $session -ArgumentList $c.GuestRoot -ScriptBlock {
                        param($root)
                        New-Item -ItemType Directory -Path "$root\payload","$root\results" -Force | Out-Null
                        # Only the guest account, Administrators and SYSTEM may read transient secrets.
                        $acl = Get-Acl -LiteralPath $root
                        $acl.SetAccessRuleProtection($true, $false)
                        foreach ($sid in @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value,'S-1-5-18','S-1-5-32-544')) {
                            $rule = [Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid), 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
                            $acl.AddAccessRule($rule)
                        }
                        Set-Acl -LiteralPath $root -AclObject $acl
                    }
                    Copy-Item -LiteralPath $c.GuestToolsPath -Destination "$($c.GuestRoot)\guest-tools.ps1" -ToSession $session
                    Copy-Item -LiteralPath $c.ScenarioPath -Destination "$($c.GuestRoot)\scenario.ps1" -ToSession $session
                    if($c.ContainsKey('ContinuationScenarioPath')){Copy-Item -LiteralPath $c.ContinuationScenarioPath -Destination "$($c.GuestRoot)\continuation.ps1" -ToSession $session}
                    $payload = Get-Item -LiteralPath $c.PayloadPath
                    if ($payload.PSIsContainer) {
                        foreach ($item in Get-ChildItem -LiteralPath $payload.FullName -Force) { Copy-Item -LiteralPath $item.FullName -Destination "$($c.GuestRoot)\payload" -Recurse -ToSession $session }
                    } else { Copy-Item -LiteralPath $payload.FullName -Destination "$($c.GuestRoot)\payload" -ToSession $session }
                    Invoke-Command -Session $session -ArgumentList $c.GuestRoot,$c.Secrets,$c.Files -ScriptBlock {
                        param($root,$secrets,$files)
                        foreach ($file in $files) {
                            if ((Get-FileHash -LiteralPath (Join-Path $root $file.GuestRelativePath) -Algorithm SHA256).Hash -ne $file.SHA256) { throw 'Staged payload hash mismatch.' }
                        }
                        $secrets | Export-Clixml -LiteralPath "$root\secrets.clixml"
                    }
                }
                'Execute' {
                    $substage='Scenario'
                    $entry='scenario.ps1'
                    if($c.ContainsKey('ExecutionEntry')){
                        if($c.ExecutionEntry -cne 'Continuation' -or -not $c.ContainsKey('ContinuationScenarioHash')){throw 'Unsupported fixed guest entry.'}
                        $expected=$c.ContinuationScenarioHash
                        Invoke-Command -Session $session -ArgumentList $c.GuestRoot,$expected -ScriptBlock {param($root,$hash) if((Get-FileHash -LiteralPath "$root\continuation.ps1").Hash -ine $hash){throw 'Initially staged continuation changed.'}}
                        $entry='continuation.ps1'
                    }
                    Invoke-Command -Session $session -ArgumentList $c.GuestRoot,([math]::Max(1,$timeoutSeconds-15)),$entry -ScriptBlock {
                        param($root,$seconds,$entry)
                        $raw=& "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$root\guest-tools.ps1" -Operation Scenario -Root $root -TimeoutSeconds $seconds -ScenarioFile $entry 2>$null
                        if ($LASTEXITCODE -ne 0) { return @{TestVmFailure='GuestOperationFailed';Substage='ChildLaunch';ExceptionClass='Other';ErrorId='ChildExitNonzero'} }
                        try { $raw | ConvertFrom-Json -ErrorAction Stop }
                        catch { return @{TestVmFailure='GuestOperationFailed';Substage='ChildProtocol';ExceptionClass='Other';ErrorId='InvalidJson'} }
                    }
                }
                'ProbeNetwork' {
                    # 30 s for the guest's link and address, then 3 s for each target.
                    $substage='Network'
                    . ([scriptblock]::Create($networkSource))
                    Invoke-Command -Session $session -ArgumentList $c.ProbeTargets,30,3000 -ScriptBlock (Get-TestVmNetworkProbe)
                }
                'Export' {
                    # Fresh diagnostics are optional: always recover existing public results.
                    $substage='CopyResults'
                    # Recover public evidence first, so even a timed-out fresh observation cannot erase it.
                    Copy-Item -LiteralPath "$($c.GuestRoot)\results" -Destination $c.ArtifactsPath -Recurse -Force -FromSession $session
                    $substage='Snapshot'
                    try { $diagnostic=Invoke-Command -Session $session -ArgumentList $c.GuestRoot -ScriptBlock {
                        param($root)
                        $raw=& "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$root\guest-tools.ps1" -Operation Snapshot -Root $root 2>$null
                        if ($LASTEXITCODE -ne 0) { return @{TestVmFailure='GuestOperationFailed';Substage='ChildLaunch';ExceptionClass='Other';ErrorId='ChildExitNonzero'} }
                        try { $raw | ConvertFrom-Json -ErrorAction Stop }
                        catch { return @{TestVmFailure='GuestOperationFailed';Substage='ChildProtocol';ExceptionClass='Other';ErrorId='InvalidJson'} }
                    } } catch { $diagnostic=@{TestVmFailure='GuestOperationFailed';Substage='Snapshot';ExceptionClass='Other';ErrorId='Other'} }
                    $substage='CopyResults'
                    # Export only explicitly public results; never raw setup/config logs or secret directories.
                    Copy-Item -LiteralPath "$($c.GuestRoot)\results" -Destination $c.ArtifactsPath -Recurse -Force -FromSession $session
                    if (-not (Test-Path -LiteralPath (Join-Path $c.ArtifactsPath 'results'))) { throw 'Export missing.' }
                    if (($diagnostic -is [System.Collections.IDictionary] -and $diagnostic.Contains('TestVmFailure')) -or $diagnostic.PSObject.Properties['TestVmFailure']) { @{Diagnostics='Failed';Detail=$diagnostic} } else { $diagnostic }
                }
                default { throw 'Unknown operation.' }
            }
        } catch {
            $code=if ($_.Exception.Message -eq 'TestVmRemotingFailed' -or $_.Exception -is [System.Management.Automation.Remoting.PSRemotingTransportException]) { 'RemotingFailed' } else { 'GuestOperationFailed' }
            $class=$_.Exception.GetType().Name
            if ($class -notin @('PSSecurityException','UnauthorizedAccessException','DirectoryNotFoundException','IOException','RuntimeException','ParameterBindingException','CommandNotFoundException','MethodInvocationException')) { $class='Other' }
            $id=($_.FullyQualifiedErrorId -split ',')[0]
            if ($id -notin @('UnauthorizedAccess','GetContentWriterDirectoryNotFoundError','CommandNotFoundException','ParameterBindingException','PathNotFound','PropertyNotFoundStrict','MethodNotFound','NamedParameterNotFound')) { $id='Other' }
            [pscustomobject]@{TestVmFailure=$code;Substage=$substage;ExceptionClass=$class;ErrorId=$id}
        } finally { if ($session) { Remove-PSSession $session } }
    }
    Receive-TestVmBoundedJob $job $TimeoutSeconds $Action
}

function Receive-TestVmBoundedJob($Job, [int]$TimeoutSeconds, [string]$Action) {
    $timer=[Diagnostics.Stopwatch]::StartNew()
    $nextNotice=30
    try {
        while ($Job.State -notin @('Completed','Failed','Stopped')) {
            $remaining=$TimeoutSeconds-$timer.Elapsed.TotalSeconds
            if ($remaining -le 0) { throw (New-TestVmFailure 'OperationTimeout') }
            Wait-Job $Job -Timeout ([int][math]::Max(1,[math]::Min(5,[math]::Ceiling($remaining)))) | Out-Null
            if ($timer.Elapsed.TotalSeconds -ge $nextNotice) {
                Write-Host ("{0}: still running ({1}s elapsed; limit {2}s)." -f $Action,[int]$timer.Elapsed.TotalSeconds,$TimeoutSeconds)
                $nextNotice+=30
            }
        }
        if ($Job.State -ne 'Completed') { throw (New-TestVmFailure 'JobFailed') }
        try { $data=@(Receive-Job $Job -ErrorAction Stop) }
        catch { throw (New-TestVmFailure 'JobFailed') }
        if ($data.Count -eq 1 -and (($data[0] -is [System.Collections.IDictionary] -and $data[0].Contains('TestVmFailure')) -or $data[0].PSObject.Properties['TestVmFailure'])) {
            $code=[string]$data[0].TestVmFailure
            if ($code -notin @('RemotingFailed','GuestOperationFailed','GuestScenarioTimeout')) { $code='GuestOperationFailed' }
            $failure=New-TestVmFailure $code
            $failure.Data['TestVmDetail']=ConvertTo-TestVmSafeDetail $data[0]
            throw $failure
        }
        $data
    } finally {
        try { Remove-Job $Job -Force -ErrorAction Stop }
        catch { throw (New-TestVmFailure 'JobCleanupFailed') }
    }
}
