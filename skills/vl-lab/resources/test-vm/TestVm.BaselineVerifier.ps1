# Standard baseline verifier for the slots of the lab settings (#402, #500).
# The engine runs the returned scriptblock in its bounded verification job. It returns exactly one Boolean.
# Any failed, unknown or exceptional result returns $false, so the slot stays Blocked.
Set-StrictMode -Version Latest
. "$PSScriptRoot\TestVm.Credential.ps1"
. "$PSScriptRoot\TestVm.LabSettings.ps1"

function Get-TestVmLabSlot {
 param([Parameter(Mandatory)][guid]$VmId,[string]$SlotsPath=(Get-TestVmLabSettingsPath))
 $data=(Read-TestVmLabSettings $SlotsPath).Data
 $match=@($data.slots|Where-Object {[string]$_.vm_id -eq [string]$VmId})
 if($match.Count -ne 1){throw 'VM is not a standard lab slot.'}
 $s=$match[0]
 [pscustomobject]@{Slot=[string]$s.slot;HostId=[string]$data.host_id;GuestUser=[string]$data.guest_user;VmId=[guid]$s.vm_id;VmName=[string]$s.vm_name
  BaselineCheckpointId=[guid]$s.baseline_checkpoint_id;BaselineCheckpointName=[string]$s.baseline_checkpoint_name
  GuestComputerName=$(if($null -ne $s.guest_computer_name){[string]$s.guest_computer_name}else{$null})}
}

# Returns the verifier for -VerifyBaseline. The engine serializes it to text for its job,
# so the expected values are frozen into the source as validated literals.
function New-TestVmStandardBaselineVerifier {
 param([Parameter(Mandatory)][guid]$VmId,[string]$SlotsPath=(Get-TestVmLabSettingsPath))
 $slot=Get-TestVmLabSlot $VmId $SlotsPath
 $implementation=(Join-Path $PSScriptRoot 'TestVm.BaselineVerifier.ps1').Replace("'","''")
 $computer=if($slot.GuestComputerName){"'$($slot.GuestComputerName)'"}else{'$null'}
 $expected="@{Slot='$($slot.Slot)';HostId='$($slot.HostId)';GuestUser='$($slot.GuestUser)';VmId='$($slot.VmId)';VmName='$($slot.VmName)';BaselineCheckpointId='$($slot.BaselineCheckpointId)';BaselineCheckpointName='$($slot.BaselineCheckpointName)';GuestComputerName=$computer}"
 [scriptblock]::Create("param(`$Context)`r`n. '$implementation'`r`nTest-TestVmStandardBaseline -Context `$Context -Expected $expected")
}

# Runs in the guest through PowerShell Direct. It reads only; it changes nothing.
function Get-TestVmGuestInventoryProbe {
 {
  param($root)
  $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
  [pscustomobject]@{ComputerName=$env:COMPUTERNAME;UserName=($identity.Name -split '\\')[-1]
   IsAdministrator=[Security.Principal.WindowsPrincipal]::new($identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
   GuestRootPresent=[bool](Test-Path -LiteralPath $root)}
 }
}

# vilya-size-exception: one ordered list of checks with one evidence record and one failure boundary.
# #436 added one check to the list.
function Test-TestVmStandardBaseline {
 param([Parameter(Mandatory)]$Context,[Parameter(Mandatory)][hashtable]$Expected,[int]$HeartbeatWaitSeconds=60)
 $checks=[Collections.Generic.List[object]]::new()
 $record=[ordered]@{Schema=1;Verifier='TestVm.StandardBaseline';Slot=$Expected.Slot;StartedUtc=[datetime]::UtcNow.ToString('o');Expected=$Expected
  Context=[ordered]@{VmId=[string]$Context['VmId'];VmName=[string]$Context['VmName'];CheckpointId=[string]$Context['CheckpointId'];CheckpointName=[string]$Context['CheckpointName'];GuestRoot=[string]$Context['GuestRoot'];ArtifactsPath=[string]$Context['ArtifactsPath']}
  Checks=$checks;Passed=$false;FailedCheck=$null;ErrorClass=$null;FinishedUtc=$null}
 function Add-Check([string]$Name,[bool]$Passed,$Observed){$checks.Add([ordered]@{Name=$Name;Passed=$Passed;Observed=$Observed});if(-not $Passed){$record.FailedCheck=$Name;throw 'Baseline check failed.'}}
 # Evidence goes into the run's own folder from Context. Without it, nothing can pass.
 $artifacts=[string]$Context['ArtifactsPath']
 if(-not $artifacts -or -not [IO.Path]::IsPathRooted($artifacts) -or -not (Test-Path -LiteralPath $artifacts -PathType Container)){return $false}
 if((Get-Item -LiteralPath $artifacts -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){return $false}
 $vmId=[guid]$Expected.VmId;$baselineId=[guid]$Expected.BaselineCheckpointId;$session=$null;$stage='Context'
 try {
  Add-Check 'Context' ($env:COMPUTERNAME -ceq $Expected.HostId -and [string]$Context['VmId'] -eq [string]$vmId -and [string]$Context['VmName'] -ceq $Expected.VmName -and [string]$Context['CheckpointId'] -eq [string]$baselineId -and [string]$Context['CheckpointName'] -ceq $Expected.BaselineCheckpointName) @{Host=$env:COMPUTERNAME}
  $stage='VmIdentity'
  $vm=Get-VM -Id $vmId -ErrorAction Stop
  Add-Check 'VmIdentity' (@($vm).Count -eq 1 -and [string]$vm.Id -eq [string]$vmId -and $vm.Name -ceq $Expected.VmName) @{Id=[string]$vm.Id;Name=[string]$vm.Name}
  $stage='BaselineParent'
  $baseline=@(Get-VMSnapshot -VM $vm -ErrorAction Stop|Where-Object {[string]$_.Id -eq [string]$baselineId})
  Add-Check 'BaselineParent' ($baseline.Count -eq 1 -and $baseline[0].Name -ceq $Expected.BaselineCheckpointName -and [string]$vm.ParentSnapshotId -eq [string]$baselineId) @{ParentSnapshotId=[string]$vm.ParentSnapshotId;BaselineFound=$baseline.Count}
  $stage='NetworkDisconnected'
  # The baseline too: a restore can put its connection back, and a run with no request changes no adapter.
  $adapters=@(Get-VMNetworkAdapter -VM $vm -ErrorAction Stop);$connected=@($adapters|Where-Object {$_.SwitchName}).Count
  $saved=@(Get-VMNetworkAdapter -VMSnapshot $baseline[0] -ErrorAction Stop|Where-Object {$_.SwitchName}).Count
  Add-Check 'NetworkDisconnected' ($connected -eq 0 -and $saved -eq 0) @{Adapters=$adapters.Count;Connected=$connected;BaselineConnected=$saved}
  # After a restore, each attached disk is a new child of the baseline checkpoint's disk at the same controller slot.
  $stage='DiskChain'
  $drives=@(Get-VMHardDiskDrive -VM $vm -ErrorAction Stop);$baseDrives=@(Get-VMHardDiskDrive -VMSnapshot $baseline[0] -ErrorAction Stop)
  $chainOk=$drives.Count -gt 0 -and $drives.Count -eq $baseDrives.Count;$disks=@()
  foreach($drive in $drives){
   $slotKey="$($drive.ControllerType)/$($drive.ControllerNumber)/$($drive.ControllerLocation)"
   $base=@($baseDrives|Where-Object {"$($_.ControllerType)/$($_.ControllerNumber)/$($_.ControllerLocation)" -eq $slotKey})
   $leaf=Get-VHD -Path $drive.Path -ErrorAction Stop
   $chainOk=$chainOk -and $base.Count -eq 1 -and [string]$leaf.ParentPath -and [string]$leaf.ParentPath -ieq [string]$base[0].Path
   $path=[string]$drive.Path;$seen=@{};$links=@()
   while($path){
    if($seen.ContainsKey($path.ToLowerInvariant()) -or $links.Count -ge 32){$chainOk=$false;break}
    $seen[$path.ToLowerInvariant()]=$true
    $vhd=Get-VHD -Path $path -ErrorAction Stop;$valid=(Test-VHD -Path $path -ErrorAction Stop) -eq $true
    $links+=[ordered]@{Path=$path;VhdType=[string]$vhd.VhdType;Valid=$valid}
    $chainOk=$chainOk -and $valid
    $path=[string]$vhd.ParentPath
   }
   $chainOk=$chainOk -and $links.Count -gt 0 -and $links[-1].VhdType -ne 'Differencing'
   $disks+=[ordered]@{Controller=$slotKey;BaselineDisk=$(if($base.Count -eq 1){[string]$base[0].Path}else{$null});Links=$links}
  }
  Add-Check 'DiskChain' $chainOk @{Disks=$disks}
  $stage='Running'
  Add-Check 'Running' ([string]$vm.State -eq 'Running') @{State=[string]$vm.State}
  $stage='Heartbeat'
  $timer=[Diagnostics.Stopwatch]::StartNew()
  do {$heartbeat=[string](Get-VM -Id $vmId -ErrorAction Stop).Heartbeat;if($heartbeat -in @('OkApplicationsHealthy','OkApplicationsUnknown')){break};Start-Sleep -Seconds 2} while($timer.Elapsed.TotalSeconds -lt $HeartbeatWaitSeconds)
  Add-Check 'Heartbeat' ($heartbeat -in @('OkApplicationsHealthy','OkApplicationsUnknown')) @{Heartbeat=$heartbeat}
  # Guest login uses the protected per-VM binding, not a caller-supplied credential. The password is never recorded.
  $stage='GuestLogin'
  $credentialPath=if($Context['CredentialPath']){[string]$Context['CredentialPath']}else{Join-Path $env:LOCALAPPDATA "Vilya\Lab\credentials\$env:COMPUTERNAME-$vmId.bin"}
  $credential=Get-TestVmCredentialFile $credentialPath $Expected.GuestUser $vmId
  $session=New-PSSession -VMId $vmId -Credential $credential -ErrorAction Stop
  Add-Check 'GuestLogin' ($null -ne $session) @{UserName=$credential.UserName;CredentialSource='ProtectedPerVmBinding'}
  $stage='GuestInventory'
  $guestRoot=[string]$Context['GuestRoot']
  Add-Check 'GuestRootContext' ($guestRoot -cmatch '^C:\\ProgramData\\NaryaTestRuns\\[0-9a-f]{32}$') @{GuestRoot=$guestRoot}
  $inventory=@(Invoke-Command -Session $session -ArgumentList $guestRoot -ScriptBlock (Get-TestVmGuestInventoryProbe) -ErrorAction Stop)
  Add-Check 'GuestInventory' ($inventory.Count -eq 1) @{Results=$inventory.Count}
  $guest=$inventory[0]
  Add-Check 'GuestAdmin' ([string]$guest.UserName -ieq $Expected.GuestUser -and $guest.IsAdministrator -eq $true) @{UserName=[string]$guest.UserName;IsAdministrator=$guest.IsAdministrator}
  $pinned=$null -ne $Expected.GuestComputerName
  Add-Check 'GuestComputerName' ([string]$guest.ComputerName -and (-not $pinned -or [string]$guest.ComputerName -ieq $Expected.GuestComputerName)) @{ObservedComputerName=[string]$guest.ComputerName;Pinned=$pinned}
  Add-Check 'GuestRootAbsent' ($guest.GuestRootPresent -eq $false) @{GuestRootPresent=$guest.GuestRootPresent}
  $record.Passed=$true
 } catch {
  $record.Passed=$false
  # A failed check already named itself. Anything else failed inside the current stage.
  if(-not $record.FailedCheck){$record.FailedCheck=$stage;$record.ErrorClass=$_.Exception.GetType().Name}
 } finally {
  if($session){try{Remove-PSSession $session -ErrorAction Stop}catch{$record.Passed=$false;$record.ErrorClass='SessionCleanupFailed'}}
 }
 $record.FinishedUtc=[datetime]::UtcNow.ToString('o')
 try {
  $file=Join-Path $artifacts ('baseline-verification-{0}.json' -f [datetime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ'))
  $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Depth 10))
  $stream=[IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
 } catch {return $false}
 return [bool]$record.Passed
}
