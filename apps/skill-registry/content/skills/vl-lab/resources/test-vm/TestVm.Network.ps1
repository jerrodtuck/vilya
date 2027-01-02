# The network of a networked run (#436). The switch and its routes are the operator's: the engine creates no switch.
# The caller owns the VM mutex. Invoke-TestVmNetworkCore and the probe run inside the bounded Hyper-V job.
Set-StrictMode -Version Latest

# The one Hyper-V boundary of the network. A refusal comes back as data, so the job keeps its reason.
function Invoke-TestVmNetworkCore {
 param([string]$Action,[guid]$VmId,[string]$VmName,[string]$SwitchName)
 $vm=Get-VM -Id $VmId
 if($vm.Name -cne $VmName){throw 'VM renamed.'}
 if($Action -eq 'DisconnectNetwork'){
  # Each adapter, with or without a record of a connection.
  foreach($adapter in @(Get-VMNetworkAdapter -VM $vm|Where-Object {$_.SwitchName})){Disconnect-VMNetworkAdapter -VMNetworkAdapter $adapter}
  if(@(Get-VMNetworkAdapter -VM (Get-VM -Id $VmId)|Where-Object {$_.SwitchName}).Count){throw 'A network adapter is still connected.'}
  return @{Refusal=$null}
 }
 $switches=@(Get-VMSwitch|Where-Object {$_.Name -eq $SwitchName})
 if($switches.Count -ne 1){return @{Refusal='NetworkSwitchAbsent'}}
 # Only a switch type with no physical adapter. An unknown type is refused too.
 if([string]$switches[0].SwitchType -notin @('Internal','Private')){return @{Refusal='NetworkSwitchExternal'}}
 $adapters=@(Get-VMNetworkAdapter -VM $vm)
 if($adapters.Count -ne 1){return @{Refusal='NetworkAdapterCount'}}
 if($Action -eq 'ConnectNetwork'){
  Connect-VMNetworkAdapter -VMNetworkAdapter $adapters[0] -SwitchName $SwitchName
  if([string]@(Get-VMNetworkAdapter -VM (Get-VM -Id $VmId))[0].SwitchName -ne $SwitchName){throw 'Network adapter readback failed.'}
 }
 @{Refusal=$null}
}

# Runs in the guest through PowerShell Direct. A target is 'IPv4:port'; no DNS name is used.
function Get-TestVmNetworkProbe {
 {
  param($targets,$readySeconds,$connectMilliseconds)
  # A link or an address that is not there yet would make each attempt fail and pass the probe. Wait for both.
  $timer=[Diagnostics.Stopwatch]::StartNew();$ready=$false
  while($true){
   foreach($adapter in @(Get-NetAdapter -Physical|Where-Object {$_.Status -eq 'Up'})){
    if(@(Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue|Where-Object {[string]$_.IPAddress -notlike '169.254.*' -and [string]$_.AddressState -eq 'Preferred'}).Count){$ready=$true}
   }
   if($ready -or $timer.Elapsed.TotalSeconds -ge $readySeconds){break}
   Start-Sleep -Milliseconds 500
  }
  $results=@(foreach($target in $targets){
   $parts=$target -split ':';$address=[Net.IPAddress]::Parse($parts[0]);$port=[int]$parts[1]
   $client=[Net.Sockets.TcpClient]::new();$connected=$false
   try{$connected=$client.ConnectAsync($address,$port).Wait($connectMilliseconds) -and $client.Connected}catch{$connected=$false}finally{$client.Dispose()}
   @{Target=[string]$target;Result=$(if($connected){'connected'}else{'no connection'})}
  })
  @{AddressReady=$ready;Results=$results}
 }
}

# The engine records the link of the operator ask. It does not read it.
function Assert-TestVmNetworkRequest([string]$Request) {
 if(-not $Request -or -not $Request.Trim() -or $Request.Length -gt 500 -or $Request -match '[\x00-\x1f]'){throw 'Network request refused: the request is the link of the operator ask, one line of at most 500 characters.'}
}

# The switch and the probe targets of one slot, only from settings that passed the slot check (#500). It writes nothing.
function Get-TestVmRunNetwork([guid]$VmId,[string]$SettingsPath=(Get-TestVmLabSettingsPath)) {
 $settings=Assert-TestVmLabSettingsChecked $SettingsPath
 $entry=@($settings.Data.slots|Where-Object {[guid]$_.vm_id -eq $VmId})
 if($entry.Count -ne 1 -or -not $entry[0].PSObject.Properties['network']){throw 'Network request refused: the slot of this VM has no network setting in the lab settings. This call changed no VM and no lease.'}
 [pscustomobject]@{SwitchName=[string]$entry[0].network.switch_name;ProbeTargets=[string[]]@($settings.Data.internet_probe_targets)}
}

function Disconnect-TestVmNetwork([hashtable]$Context,[int]$TimeoutSeconds) {
 $null=Invoke-TestVmOperationLocked DisconnectNetwork $Context $TimeoutSeconds
}

function Invoke-TestVmNetworkStep([string]$Action,[hashtable]$Context,[int]$TimeoutSeconds) {
 $result=@(Invoke-TestVmOperationLocked $Action $Context $TimeoutSeconds)
 if($result.Count -ne 1 -or $null -eq $result[0]){throw (New-TestVmFailure 'NetworkProbeInvalid')}
 if($result[0].Refusal){throw (New-TestVmFailure ([string]$result[0].Refusal))}
}

# Between Stage and the scenario: connect for a request, or drop the connection that an earlier run of this lease made.
function Invoke-TestVmRunNetworkStage($Network,$Evidence,[string]$Output,[hashtable]$Context,[int]$TimeoutSeconds) {
 if($Network){
  Write-TestVmProgress $Evidence $Output 'Network'
  Connect-TestVmRunNetwork $Network $Evidence.Network $Context $TimeoutSeconds
  $Evidence.Events += 'NetworkConnected'
 } else { Disconnect-TestVmNetwork $Context $TimeoutSeconds }
}

# A networked run that leaves its lease Blocked disconnects. A failure marks the returned evidence; run.json is already written.
function Disconnect-TestVmBlockedRunNetwork($Record,[hashtable]$Context,[int]$TimeoutSeconds) {
 try{Disconnect-TestVmNetwork $Context $TimeoutSeconds}catch{$Record.DisconnectFailed=$true}
}

# Connects under the reservation and proves from the guest that no probe target answers.
# Record is the run's Network evidence. Any failure after the connect call disconnects again.
function Connect-TestVmRunNetwork($Network,$Record,[hashtable]$Context,[int]$TimeoutSeconds) {
 $Context.SwitchName=$Network.SwitchName;$Context.ProbeTargets=$Network.ProbeTargets
 Invoke-TestVmNetworkStep InspectNetwork $Context $TimeoutSeconds
 # Recorded before the connect call, so each later reader of the lease knows.
 $v=Assert-TestVmGrant $Context.VmId $Context.ReservationPath $Context.Token $Context.Generation $Context.CheckpointId
 $v|Add-Member -NotePropertyName network_connected -NotePropertyValue ([ordered]@{switch_name=$Network.SwitchName;request=$Record.Request;recorded_utc=[datetime]::UtcNow.ToString('o')}) -Force
 Write-TestVmLease $Context.ReservationPath $v
 try {
  Invoke-TestVmNetworkStep ConnectNetwork $Context $TimeoutSeconds
  $probe=@(Invoke-TestVmOperationLocked ProbeNetwork $Context $TimeoutSeconds)
  if($probe.Count -ne 1 -or $null -eq $probe[0]){throw (New-TestVmFailure 'NetworkProbeInvalid')}
  $Record.Probe=@(@($probe[0].Results)|Where-Object {$null -ne $_}|ForEach-Object {[ordered]@{Target=[string]$_.Target;Result=[string]$_.Result}})
  if(@($Record.Probe|Where-Object {$_.Result -ceq 'connected'}).Count){throw (New-TestVmFailure 'NetworkInternetReachable')}
  if($probe[0].AddressReady -isnot [bool] -or -not $probe[0].AddressReady){throw (New-TestVmFailure 'NetworkGuestNotReady')}
  $observed=@($Record.Probe|ForEach-Object {"$($_.Target)=$($_.Result)"}) -join ';'
  if($observed -cne (@($Network.ProbeTargets|ForEach-Object {"$_=no connection"}) -join ';')){throw (New-TestVmFailure 'NetworkProbeInvalid')}
 } catch {
  try{Disconnect-TestVmNetwork $Context $TimeoutSeconds}catch{$Record.DisconnectFailed=$true}
  throw
 }
}
