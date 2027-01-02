# The network of a networked run (#436). Fake transport, Hyper-V and guest calls only: no VM and no elevation.
# The real lease, runner, checked return, network core and settings code run. -Only runs the named cases.
param([string[]]$Only)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.SessionPlan.ps1"
. "$PSScriptRoot\TestVm.SessionEngine.ps1"
$testRoot=Join-Path $env:TEMP ('vilya-network-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testRoot|Out-Null
function Get-TestVmStateRoot {Join-Path $testRoot 'state'}
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $testRoot
function Assert($Condition,[string]$Message){if(-not $Condition){throw "Assertion failed: $Message"}}
function DeniedFor([scriptblock]$Action,[string]$Pattern){$message='';try{& $Action|Out-Null}catch{$message=$_.Exception.Message};Assert ($message -match $Pattern) "Expected denial matching '$Pattern'; observed '$message'"}
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]500GB}}

$targets=@('192.0.2.1:443','198.51.100.1:443')
$labSwitch='fixture-isolated'

# Fake Hyper-V. The network core of the engine runs against it, also through the fake transport.
$script:hv=@{}
function Reset-Hv {$script:hv=@{SwitchType='Internal';Switches=1;Adapters=@('');Changes=@();Stuck=$false}}
function Get-VM {param($Id,$ErrorAction) [pscustomobject]@{Id=$Id;Name='narya-test-fixture'}}
function Get-VMSwitch {@(for($i=0;$i -lt $script:hv.Switches;$i++){[pscustomobject]@{Name=$labSwitch;SwitchType=$script:hv.SwitchType}})}
function Get-VMNetworkAdapter {param($VM,$ErrorAction) $i=0;foreach($name in @($script:hv.Adapters)){[pscustomobject]@{Index=$i;SwitchName=$name};$i++}}
function Connect-VMNetworkAdapter {param($VMNetworkAdapter,$SwitchName) $script:hv.Changes+="Connect:$SwitchName";$script:hv.Adapters[$VMNetworkAdapter.Index]=$SwitchName}
function Disconnect-VMNetworkAdapter {param($VMNetworkAdapter) $script:hv.Changes+="Disconnect:$($VMNetworkAdapter.Index)";if(-not $script:hv.Stuck){$script:hv.Adapters[$VMNetworkAdapter.Index]=''}}

# Fake transport. Each call goes to one ordered list. The network actions run the real core.
$script:realTransport=${function:Invoke-TestVmOperationLocked}
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){
 $script:calls+=$Action
 if($Action -eq $script:failAction){throw 'Fixture operation failure'}
 switch($Action){
  'Inspect' {return @{Id=$script:vmId;CheckpointId=$script:baselineId;State='Running';Name='narya-test-fixture'}}
  'Execute' {return 0}
  'Export' {return}
  'ProbeNetwork' {
   return @{AddressReady=$script:ready;Results=@($Context.ProbeTargets|ForEach-Object {@{Target=$_;Result=$(if($_ -eq $script:reachable){'connected'}else{'no connection'})}})}
  }
  {$_ -like '*Network'} {
   if($Action -eq 'ConnectNetwork'){$script:recordAtConnect=(Read-TestVmLease $Context.ReservationPath).network_connected}
   return (Invoke-TestVmNetworkCore -Action $Action -VmId $Context.VmId -VmName 'narya-test-fixture' -SwitchName ([string]$Context['SwitchName']))
  }
 }
}

function Write-Settings([switch]$NoNetwork,[switch]$Unchecked,$Network=@{switch_name=$labSwitch},$Targets=$targets,[switch]$NoTargets){
 $slot=[ordered]@{slot='01';vm_id=[string]$script:vmId;vm_name='narya-test-fixture';baseline_checkpoint_id=[string]$script:baselineId;baseline_checkpoint_name='fixture-baseline';guest_computer_name=$null}
 if(-not $NoNetwork){$slot.network=$Network}
 $data=[ordered]@{version=1;host_id=$env:COMPUTERNAME;guest_user='lab-admin';slots=@($slot)}
 if(-not $NoTargets){$data.internet_probe_targets=$Targets}
 $path=Get-TestVmLabSettingsPath
 New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force|Out-Null
 $data|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $path -Encoding UTF8
 if(-not $Unchecked){Write-TestVmLabCheckRecord $path (Read-TestVmLabSettings $path).Sha256}
}

$scenario=Join-Path $testRoot 'scenario.ps1';$payload=Join-Path $testRoot 'build.bin'
'exit 0'|Set-Content $scenario;'fixture build'|Set-Content $payload
$script:verifier={param($context) $true}
function Reserve {New-TestVmReservation $script:vmId $script:baselineId fixture/repo 436 fixture run ([datetime]::UtcNow.AddHours(1))}
function Run($Grant,[hashtable]$Extra=@{}){
 $script:artifacts=Join-Path $testRoot ([guid]::NewGuid().ToString('N'))
 $parameters=@{ScenarioPath=$scenario;PayloadPath=$payload;CheckpointName='fixture-baseline';VmName='narya-test-fixture';VmId=$script:vmId;Credential=[pscredential]::new('guest',(ConvertTo-SecureString 'fixture' -AsPlainText -Force));GuestOnly=$true;ArtifactsPath=$script:artifacts;ReservationPath=$Grant.ReservationPath;Token=$Grant.Token;Generation=$Grant.Generation;VerifyBaseline=$script:verifier}
 foreach($key in $Extra.Keys){$parameters[$key]=$Extra[$key]}
 Invoke-TestVmRun @parameters -WarningAction SilentlyContinue
}
function Get-Context($Run){@{VmId=$script:vmId;VmName='narya-test-fixture';CheckpointId=$script:baselineId;ArtifactsPath=$script:artifacts;GuestRoot=$Run.GuestRoot}}
function Complete($Grant,$Context){Complete-TestVmReservation $script:vmId $script:baselineId $Grant.ReservationPath $Grant.Token $Grant.Generation $Context $script:verifier 20}
$request=@{NetworkRequest='https://example.invalid/ask'}

$cases=[ordered]@{
 'no request: no adapter call, on a slot with and without the setting' = {
  foreach($without in @($true,$false)){
   Write-Settings -NoNetwork:$without;$script:calls=@();Reset-Hv;$script:vmId=$script:vmId
   Remove-Item -LiteralPath (Get-TestVmStateRoot) -Recurse -Force -ErrorAction SilentlyContinue
   $r=Run (Reserve)
   Assert ($r.ExitCode -eq 0 -and @($script:calls|Where-Object {$_ -like '*Network'}).Count -eq 0 -and $script:hv.Changes.Count -eq 0 -and -not $r.PSObject.Properties['Network']) "no adapter call; observed '$($script:calls -join ',')'"
  }
 }
 'a request connects after Stage and before Execute, with the record before the connect call' = {
  $g=Reserve;$r=Run $g $request
  Assert ($r.ExitCode -eq 0 -and ($script:calls -join ',') -eq 'Inspect,Inspect,Preflight,Restore,Ready,Stage,InspectNetwork,ConnectNetwork,ProbeNetwork,Execute,Export') "order; observed '$($script:calls -join ',')'"
  Assert ($script:recordAtConnect.switch_name -ceq $labSwitch -and $script:recordAtConnect.request -ceq $request.NetworkRequest) 'network_connected is in the lease before the connect call'
  $evidence=(Get-Content -LiteralPath (Join-Path $script:artifacts 'run.json') -Raw|ConvertFrom-Json).Network
  Assert ($evidence.Request -ceq $request.NetworkRequest -and $evidence.SwitchName -ceq $labSwitch -and (@($evidence.Probe|ForEach-Object {"$($_.Target)=$($_.Result)"}) -join ';') -ceq '192.0.2.1:443=no connection;198.51.100.1:443=no connection') 'evidence has the request and each target'
  Assert ($script:hv.Adapters[0] -eq $labSwitch) 'the adapter stays connected until the return'
 }
 'a request on a slot without the setting is refused before a change to the VM' = {
  Write-Settings -NoNetwork;$g=Reserve;$before=(Get-FileHash -LiteralPath $g.ReservationPath).Hash
  DeniedFor {Run $g $request} '^Network request refused: the slot of this VM has no network setting'
  Assert (($script:calls -join ',') -eq 'Inspect' -and $script:hv.Changes.Count -eq 0 -and (Get-FileHash -LiteralPath $g.ReservationPath).Hash -eq $before -and -not (Test-Path -LiteralPath $script:artifacts)) "refusal changes nothing; observed '$($script:calls -join ',')'"
 }
 'a request with settings that the slot check did not pass, and an empty request, are refused' = {
  $g=Reserve;Write-Settings -Unchecked -Network @{switch_name='other'}
  DeniedFor {Run $g $request} 'not the file that last passed the slot check'
  Write-Settings
  DeniedFor {Run $g @{NetworkRequest=''}} '^Network request refused: the request is the link'
  Assert (@($script:calls|Where-Object {$_ -ne 'Inspect'}).Count -eq 0) 'no VM action'
 }
 'an absent switch, an External switch, no adapter and two adapters are each refused' = {
  $rows=@(
   @{Code='NetworkSwitchAbsent';Change={$script:hv.Switches=0}},
   @{Code='NetworkSwitchAbsent';Change={$script:hv.Switches=2}},
   @{Code='NetworkSwitchExternal';Change={$script:hv.SwitchType='External'}},
   @{Code='NetworkAdapterCount';Change={$script:hv.Adapters=@()}},
   @{Code='NetworkAdapterCount';Change={$script:hv.Adapters=@('','')}})
  foreach($row in $rows){
   Reset-Hv;& $row.Change;$script:calls=@();Remove-Item -LiteralPath (Get-TestVmStateRoot) -Recurse -Force -ErrorAction SilentlyContinue
   $g=Reserve;$r=Run $g $request
   Assert ($r.ExitCode -ne 0 -and $r.FailureStage -eq 'Network' -and $r.FailureCode -eq $row.Code) "$($row.Code); observed '$($r.FailureCode)'"
   Assert ($script:hv.Changes.Count -eq 0 -and $script:calls -notcontains 'ConnectNetwork' -and $script:calls -notcontains 'Execute' -and -not (Read-TestVmLease $g.ReservationPath).PSObject.Properties['network_connected']) "$($row.Code) changes no adapter and starts no scenario"
   Complete $g (Get-Context $r)
   Assert ((Read-TestVmLease $g.ReservationPath).state -eq 'Available') "$($row.Code) returns by the normal checked return"
  }
 }
 'the connect call itself refuses an External switch' = {
  $script:hv.SwitchType='External'
  $result=Invoke-TestVmNetworkCore -Action ConnectNetwork -VmId $script:vmId -VmName 'narya-test-fixture' -SwitchName $labSwitch
  Assert ($result.Refusal -eq 'NetworkSwitchExternal' -and $script:hv.Changes.Count -eq 0) 'refused at the connect call'
 }
 'a probe that connects stops the run, and the adapter is disconnected' = {
  $script:reachable=$targets[1];$g=Reserve;$r=Run $g $request
  Assert ($r.FailureCode -eq 'NetworkInternetReachable' -and $script:calls -notcontains 'Execute') "stopped before the scenario; observed '$($r.FailureCode)'"
  Assert ($script:hv.Adapters[0] -eq '' -and ($script:hv.Changes -join ',') -eq "Connect:$labSwitch,Disconnect:0") 'disconnected'
  Assert (@($r.Network.Probe|Where-Object {$_.Result -eq 'connected'}).Count -eq 1) 'the evidence names the target that connected'
 }
 'a guest with no address, and a probe call that fails, stop the run and disconnect' = {
  $script:ready=$false;$r=Run (Reserve) $request
  Assert ($r.FailureCode -eq 'NetworkGuestNotReady' -and $script:calls -notcontains 'Execute' -and $script:hv.Adapters[0] -eq '') "not ready; observed '$($r.FailureCode)'"
  Remove-Item -LiteralPath (Get-TestVmStateRoot) -Recurse -Force;$script:ready=$true;$script:calls=@();$script:failAction='ProbeNetwork'
  $r=Run (Reserve) $request
  Assert ($r.ExitCode -ne 0 -and $r.FailureStage -eq 'Network' -and $script:calls -notcontains 'Execute' -and $script:hv.Adapters[0] -eq '') 'a failed probe call is not a pass'
 }
 'a disconnect that fails after a bad probe leaves the lease Blocked' = {
  $script:reachable=$targets[0];$script:hv.Stuck=$true;$g=Reserve;$r=Run $g $request
  Assert ($r.Network.DisconnectFailed -and (Read-TestVmLease $g.ReservationPath).state -eq 'Blocked' -and $script:calls -notcontains 'Execute') 'Blocked'
 }
 'a run that leaves its lease Blocked after a good probe does not leave the slot connected' = {
  $g=Reserve;$inner=${function:Invoke-TestVmOperationLocked}
  function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){if($Action -eq 'Export'){throw 'Fixture export failure'};& $inner $Action $Context $TimeoutSeconds}
  $r=Run $g $request
  Assert ($r.Export -eq 'Failed' -and (Read-TestVmLease $g.ReservationPath).state -eq 'Blocked' -and $script:hv.Adapters[0] -eq '') "Blocked and disconnected; adapter '$($script:hv.Adapters[0])'"
 }
 'BeforeAndAfter disconnects after its restore, and a later run without a request disconnects first' = {
  $r=Run (Reserve) ($request+@{ResetPolicy='BeforeAndAfter'})
  Assert ($r.Clean -and (($script:calls -join ',') -match 'Export,Restore,DisconnectNetwork,Ready$') -and $script:hv.Adapters[0] -eq '') "observed '$($script:calls -join ',')'"
  Remove-Item -LiteralPath (Get-TestVmStateRoot) -Recurse -Force;$g=Reserve;$null=Run $g $request;$script:calls=@()
  $r=Run $g
  Assert (($script:calls -join ',') -eq 'Inspect,Inspect,Preflight,Restore,Ready,Stage,DisconnectNetwork,Execute,Export' -and $script:hv.Adapters[0] -eq '') "no scenario runs connected without a request; observed '$($script:calls -join ',')'"
 }
 'Complete disconnects each adapter, also with no record, when the settings file changed' = {
  $g=Reserve;$r=Run $g
  $script:hv.Adapters=@('a','b');$script:calls=@();Write-Settings -Unchecked -NoNetwork
  Complete $g (Get-Context $r)
  Assert (($script:calls -join ',') -eq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready' -and ($script:hv.Adapters -join '') -eq '' -and (Read-TestVmLease $g.ReservationPath).state -eq 'Available') "observed '$($script:calls -join ',')'"
 }
 'the return disconnects again after Restore puts a connection back' = {
  $g=Reserve;$r=Run $g
  function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){if($Action -eq 'Restore'){$script:hv.Adapters=@($labSwitch)};if($Action -like '*Network'){return (Invoke-TestVmNetworkCore -Action $Action -VmId $Context.VmId -VmName 'narya-test-fixture')}}
  Complete $g (Get-Context $r)
  Assert ($script:hv.Adapters[0] -eq '') 'disconnected after the restore'
 }
 'a return with an adapter that stays connected leaves the lease Blocked' = {
  $g=Reserve;$r=Run $g $request;$script:hv.Stuck=$true
  DeniedFor {Complete $g (Get-Context $r)} 'Return failed'
  Assert ((Read-TestVmLease $g.ReservationPath).state -eq 'Blocked') 'Blocked'
 }
 'the session owned return disconnects' = {
  $g=Reserve;$r=Run $g $request;$script:calls=@()
  $path=Join-Path $testRoot 'verify.ps1';'param($Context) $true'|Set-Content $path
  function Assert-TestVmSessionScript {}
  $plan=[pscustomobject]@{VmId=[string]$script:vmId;BaselineCheckpointId=[string]$script:baselineId;SessionId='fixture';RunId='run';VerifierPath=$path;VerifierHash='x';OperationTimeoutSeconds=20}
  Invoke-TestVmSessionOwnedReturn ([pscustomobject]@{Plan=$plan}) $g (Get-Context $r)
  Assert ($script:calls[0] -eq 'DisconnectNetwork' -and $script:hv.Adapters[0] -eq '') "observed '$($script:calls -join ',')'"
 }
 'the probe reports a listener as connected and a closed port as no connection' = {
  function Get-NetAdapter {param([switch]$Physical) [pscustomobject]@{Status='Up';ifIndex=1}}
  function Get-NetIPAddress {param($InterfaceIndex,$AddressFamily,$ErrorAction) [pscustomobject]@{IPAddress=$script:address;AddressState='Preferred'}}
  $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$listener.Start()
  $closed=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback,0);$closed.Start();$closedPort=$closed.LocalEndpoint.Port;$closed.Stop()
  try{
   $script:address='192.0.2.10'
   $result=& (Get-TestVmNetworkProbe) @("127.0.0.1:$($listener.LocalEndpoint.Port)","127.0.0.1:$closedPort") 1 2000
   Assert ($result.AddressReady -and (@($result.Results|ForEach-Object {$_.Result}) -join ',') -eq 'connected,no connection') "observed '$(@($result.Results|ForEach-Object {$_.Result}) -join ',')'"
   $script:address='169.254.1.1'
   $result=& (Get-TestVmNetworkProbe) @("127.0.0.1:$closedPort") 1 500
   Assert (-not $result.AddressReady) 'a link-local address is not ready'
   DeniedFor {& (Get-TestVmNetworkProbe) @('example.invalid:443') 0 500} 'invalid IP address'
  }finally{$listener.Stop()}
 }
 'the real transport job runs each network action, and connects only a recorded connection' = {
  # In-process job: the job script block of the real transport runs here, with the fake cmdlets.
  function Start-Job {param([object[]]$ArgumentList,[scriptblock]$ScriptBlock) $job=[pscustomobject]@{State='Completed';Output=@()};try{$job.Output=@(& $ScriptBlock @ArgumentList)}catch{$job.State='Failed'};$job}
  function Wait-Job {param($Job,$Timeout) $Job}
  function Receive-Job {param($Job,$ErrorAction) $Job.Output}
  function Remove-Job {param($Job,[switch]$Force,$ErrorAction)}
  function Import-Module {param($Name,$ErrorAction)}
  function New-PSSession {param($VMId,$Credential,$ErrorAction) 'fixture-session'}
  function Remove-PSSession {param($Session)}
  function Invoke-Command {param($Session,$ArgumentList,$ScriptBlock) $script:guest=@{Arguments=$ArgumentList;Script=[string]$ScriptBlock};@{AddressReady=$true;Results=@()}}
  $g=Reserve
  $context=@{VmId=$script:vmId;VmName='narya-test-fixture';CheckpointId=$script:baselineId;ReservationPath=$g.ReservationPath;Token=$g.Token;Generation=$g.Generation;SwitchName=$labSwitch;ProbeTargets=[string[]]$targets;Credential='fixture'}
  Assert ($null -eq (& $script:realTransport InspectNetwork $context 20).Refusal) 'inspect'
  DeniedFor {& $script:realTransport ConnectNetwork $context 20} 'connection is not recorded'
  Assert ($script:hv.Changes.Count -eq 0) 'no change without a record'
  $v=Read-TestVmLease $g.ReservationPath;$v|Add-Member -NotePropertyName network_connected -NotePropertyValue @{switch_name=$labSwitch};Write-TestVmLease $g.ReservationPath $v
  $null=& $script:realTransport ConnectNetwork $context 20
  Assert ($script:hv.Adapters[0] -eq $labSwitch) 'connected'
  $probe=& $script:realTransport ProbeNetwork $context 20
  Assert ($probe.AddressReady -and (@($script:guest.Arguments[0]) -join ',') -eq ($targets -join ',') -and $script:guest.Arguments[1] -eq 30 -and $script:guest.Arguments[2] -eq 3000 -and $script:guest.Script -match 'ConnectAsync') 'the probe and its targets go to the guest'
  # A grant that is only for a return cannot connect, and can disconnect.
  $v=Read-TestVmLease $g.ReservationPath;$v|Add-Member -NotePropertyName grant_scope -NotePropertyValue ReturnOnly;Write-TestVmLease $g.ReservationPath $v
  $context.ReturnOnly=$true
  DeniedFor {& $script:realTransport ConnectNetwork $context 20} 'Return-only grant'
  $null=& $script:realTransport DisconnectNetwork $context 20
  Assert ($script:hv.Adapters[0] -eq '') 'disconnected'
 }
 'the settings refuse a wrong network key and wrong or absent probe targets' = {
  foreach($network in @('fixture',@{},@{switch_name=''},@{switch_name=5},@{switch_name='a';extra='b'},$null)){
   Write-Settings -Unchecked -Network $network
   DeniedFor {Read-TestVmLabSettings} "key 'network' is not an object with one text value"
  }
  foreach($bad in @('192.0.2.1:443',@(),@('example.invalid:443'),@('192.0.2.1'),@('192.0.2.1:70000'),@('192.0.2.999:443'))){
   Write-Settings -Unchecked -Targets $bad
   DeniedFor {Read-TestVmLabSettings} "key 'internet_probe_targets' is not a list"
  }
  foreach($local in @('127.0.0.1:443','10.1.2.3:443','172.16.0.1:443','192.168.1.1:443','169.254.1.1:443','224.0.0.1:443','0.0.0.0:443')){
   Write-Settings -Unchecked -Targets @($local)
   DeniedFor {Read-TestVmLabSettings} 'private, loopback, link-local or multicast address'
  }
  Write-Settings -Unchecked -NoTargets
  DeniedFor {Read-TestVmLabSettings} "needs the key 'internet_probe_targets'"
  Write-Settings -NoNetwork -NoTargets;$null=Read-TestVmLabSettings
 }
 'the session plan takes a network block with one request, and needs more time for it' = {
  function Assert-TestVmSessionPrivatePath([string]$Path,[switch]$Directory){Get-Item -LiteralPath $Path}
  function Assert-TestVmSessionScript {}
  $dir=Join-Path $testRoot 'plan-payload';New-Item -ItemType Directory $dir|Out-Null;'x'|Set-Content (Join-Path $dir 'build.bin')
  $pins=@{};Get-ChildItem $PSScriptRoot -File|Where-Object {$_.Name -like 'TestVm.*.ps1' -or $_.Name -in @('TestVm.Session.Native.cs','Invoke-TestVmSession.ps1','Checkpoint-TestVm.ps1')}|ForEach-Object {$pins[$_.Name]=(Get-FileHash $_.FullName).Hash}
  Assert $pins.ContainsKey('TestVm.Network.ps1') 'the network file is a pinned source'
  $plan=@{Version=1;HostId=$env:COMPUTERNAME;VmId=[string]$script:vmId;VmName='narya-test-fixture';NamePrefix='narya-test-';BaselineCheckpointId=[string]$script:baselineId;BaselineCheckpointName='fixture';OwnerRepo='fixture/repo';Issue='436';SessionId='fixture';RunId='fixture';ArtifactsPath=(Join-Path $testRoot 'plan-artifacts');DeadlineUtc=[datetime]::UtcNow.AddHours(1).ToString('o');ExpiresUtc=[datetime]::UtcNow.AddHours(2).ToString('o');PreflightTimeoutSeconds=10;ScenarioTimeoutSeconds=10;OperationTimeoutSeconds=5;BootTimeoutSeconds=10;ReturnTimeoutSeconds=31;ScenarioPhaseTimeoutSeconds=65;AuthorityRef='f';ReturnAuthorityRef='f';GuestConsentAuthorityRef='f';CheckpointName='fixture-run';BuildId='f';PreflightPath='f';PreflightHash='f';VerifierPath='f';VerifierHash='f';ScenarioPath='f';ScenarioHash='f';SourcePins=$pins;PayloadPath=$dir;PayloadFiles=@(@{Path='build.bin';Hash=(Get-FileHash (Join-Path $dir 'build.bin')).Hash});network=@{request='https://example.invalid/ask'}}
  $file=Join-Path $testRoot 'plan.json'
  function Read-Plan {$plan|ConvertTo-Json -Depth 6|Set-Content $file -Encoding UTF8;Read-TestVmSessionPlan $file (Get-FileHash $file).Hash}
  Assert ((Read-Plan).network.request -ceq $request.NetworkRequest) 'a networked plan with enough time is admitted'
  $plan.ScenarioPhaseTimeoutSeconds=64;DeniedFor {Read-Plan} 'Session timing';$plan.ScenarioPhaseTimeoutSeconds=65
  $plan.ReturnTimeoutSeconds=30;DeniedFor {Read-Plan} 'Session timing'
  $plan.Remove('network');DeniedFor {Read-Plan} 'Session timing'
  $plan.ReturnTimeoutSeconds=31;$null=Read-Plan
  foreach($block in @('link',@{},@{request=5},@{request='a';hosts='b'})){$plan.network=$block;DeniedFor {Read-Plan} 'Session network block'}
  $plan.network=@{request=' '};DeniedFor {Read-Plan} 'Network request refused'
 }
}
try{
 $passed=0
 foreach($name in $cases.Keys){
  if($Only -and $name -notin $Only){continue}
  Remove-Item -LiteralPath (Get-TestVmStateRoot) -Recurse -Force -ErrorAction SilentlyContinue
  $script:vmId=[guid]::NewGuid();$script:baselineId=[guid]::NewGuid();$script:calls=@();$script:failAction='';$script:reachable='';$script:ready=$true;$script:recordAtConnect=$null
  Reset-Hv;Write-Settings
  & $cases[$name]
  $passed++;Write-Host "PASS $name"
 }
 Write-Host "$passed network cases passed"
}finally{
 $resolved=[IO.Path]::GetFullPath($testRoot);$temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-network-*'){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
