# Focused checks (#402) for the standard baseline verifier. Fake Hyper-V and guest calls only.
# No VM, session, lease or credential file is used, except one fake-ID job that fails at Get-VM.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.BaselineVerifier.ps1"
function Assert($condition,$message){if(-not $condition){Write-Host "FAIL $message";throw $message}}
$root=Join-Path $env:TEMP ('vilya-baseline-verifier-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
$vmId=[guid]::NewGuid();$baselineId=[guid]::NewGuid();$secret='fixture-only-not-a-password'
$expected=@{Slot='02';HostId=$env:COMPUTERNAME;GuestUser='lab-admin';VmId=[string]$vmId;VmName='narya-lab-fixture';BaselineCheckpointId=[string]$baselineId;BaselineCheckpointName='clean-fixture';GuestComputerName='LAB-FIXTURE'}
$guestRoot='C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')
$disk='C:\fixture\disks'

# Fakes shadow the Hyper-V and remoting cmdlets. Each case changes one field of $script:fx.
function Reset-Fixture {
 $script:fx=@{VmName='narya-lab-fixture';Parent=$baselineId;State='Running';Heartbeat='OkApplicationsUnknown';BrokenLink='';GetVmThrows=$false;Switch='';BaselineSwitch='';LoginThrows=$false
  Guest=[pscustomobject]@{ComputerName='LAB-FIXTURE';UserName='lab-admin';IsAdministrator=$true;GuestRootPresent=$false}}
}
function Get-VM {[CmdletBinding()]param([guid]$Id)
 if($script:fx.GetVmThrows){throw 'fixture host failure'}
 [pscustomobject]@{Id=$Id;Name=$script:fx.VmName;State=$script:fx.State;ParentSnapshotId=$script:fx.Parent;Heartbeat=$script:fx.Heartbeat}}
function Get-VMSnapshot {[CmdletBinding()]param($VM)
 @([pscustomobject]@{Id=$baselineId;Name='clean-fixture'},[pscustomobject]@{Id=[guid]::NewGuid();Name='402-02-run'})}
function Get-VMNetworkAdapter {[CmdletBinding()]param($VM,$VMSnapshot) [pscustomobject]@{SwitchName=$(if($VMSnapshot){$script:fx.BaselineSwitch}else{$script:fx.Switch})}}
function Get-VMHardDiskDrive {[CmdletBinding()]param($VM,$VMSnapshot)
 $path=if($VMSnapshot){"$disk\baseline.avhdx"}else{"$disk\current.avhdx"}
 [pscustomobject]@{ControllerType='SCSI';ControllerNumber=0;ControllerLocation=0;Path=$path}}
function Get-VHD {[CmdletBinding()]param([string]$Path)
 $parents=@{"$disk\current.avhdx"="$disk\baseline.avhdx";"$disk\baseline.avhdx"="$disk\child.vhdx";"$disk\child.vhdx"='C:\fixture\golden.vhdx'}
 $type=if($parents.ContainsKey($Path)){'Differencing'}else{'Dynamic'}
 [pscustomobject]@{Path=$Path;ParentPath=$(if($parents.ContainsKey($Path)){$parents[$Path]}else{''});VhdType=$type}}
function Test-VHD {[CmdletBinding()]param([string]$Path) $Path -ne $script:fx.BrokenLink}
function New-PSSession {[CmdletBinding()]param([guid]$VMId,[pscredential]$Credential)
 if($script:fx.LoginThrows){throw [Management.Automation.Remoting.PSRemotingTransportException]::new('fixture login refused')}
 [pscustomobject]@{Fixture='session'}}
function Invoke-Command {[CmdletBinding()]param($Session,$ArgumentList,[scriptblock]$ScriptBlock) $script:fx.Guest}
function Remove-PSSession {[CmdletBinding()]param($Session)}
function Get-TestVmCredentialFile($Path,$ExpectedUserName,$VmId){[pscredential]::new($ExpectedUserName,(ConvertTo-SecureString $secret -AsPlainText -Force))}

function Invoke-Case([string]$Name,[scriptblock]$Change,[hashtable]$CaseExpected=$expected,[string]$CaseGuestRoot=$guestRoot){
 Reset-Fixture;& $Change
 $artifacts=Join-Path $root $Name;New-Item -ItemType Directory -Path $artifacts|Out-Null
 $context=@{VmId=$vmId;VmName='narya-lab-fixture';CheckpointId=$baselineId;CheckpointName='clean-fixture';GuestRoot=$CaseGuestRoot;ArtifactsPath=$artifacts}
 $out=@(Test-TestVmStandardBaseline -Context $context -Expected $CaseExpected -HeartbeatWaitSeconds 1)
 Assert ($out.Count -eq 1 -and $out[0] -is [bool]) "$Name returns exactly one Boolean"
 $files=@(Get-ChildItem -LiteralPath $artifacts -Filter 'baseline-verification-*.json')
 Assert ($files.Count -eq 1) "$Name writes one evidence file into Context.ArtifactsPath"
 $text=Get-Content -LiteralPath $files[0].FullName -Raw
 Assert ($text -notmatch [regex]::Escape($secret)) "$Name evidence holds no secret"
 [pscustomobject]@{Result=$out[0];Evidence=($text|ConvertFrom-Json)}
}

try {
 $r=Invoke-Case 'pass' {}
 Assert ($r.Result -eq $true -and $r.Evidence.Passed -eq $true) 'All checks pass returns true'
 $names=@($r.Evidence.Checks|ForEach-Object {$_.Name})
 foreach($n in @('Context','VmIdentity','BaselineParent','NetworkDisconnected','DiskChain','Running','Heartbeat','GuestLogin','GuestInventory','GuestAdmin','GuestComputerName','GuestRootAbsent')){Assert ($names -contains $n) "Evidence records check $n"}
 Assert (@($r.Evidence.Checks|Where-Object {-not $_.Passed}).Count -eq 0) 'Passing evidence has no failed check'
 $chain=@($r.Evidence.Checks|Where-Object Name -eq 'DiskChain')[0].Observed.Disks[0].Links
 Assert ($chain.Count -eq 4 -and $chain[-1].VhdType -eq 'Dynamic') 'Evidence records the full disk chain'

 $unpinned=$expected.Clone();$unpinned.GuestComputerName=$null
 $r=Invoke-Case 'unpinned-name' {} $unpinned
 $observed=@($r.Evidence.Checks|Where-Object Name -eq 'GuestComputerName')[0].Observed
 Assert ($r.Result -eq $true -and $observed.ObservedComputerName -eq 'LAB-FIXTURE' -and $observed.Pinned -eq $false) 'Unpinned name passes and records the observed name'

 # The unstarted Resume mode (#425) gives the verifier an engine-made GuestRoot that no run staged.
 $placeholder=New-TestVmVerifierGuestRoot
 $r=Invoke-Case 'unstarted-placeholder' {} $expected $placeholder
 $guestChecks=@($r.Evidence.Checks|Where-Object {$_.Name -in @('GuestRootContext','GuestRootAbsent') -and $_.Passed})
 Assert ($r.Result -eq $true -and $guestChecks.Count -eq 2 -and $r.Evidence.Context.GuestRoot -ceq $placeholder -and $placeholder -cne $guestRoot) 'Unstarted placeholder GuestRoot passes GuestRootContext and GuestRootAbsent'

 # The example file is complete and valid after the user replaces each example value (#500).
 $example=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'lab-slots.example.json') -Raw|ConvertFrom-Json
 $example.host_id=$env:COMPUTERNAME
 foreach($entry in $example.slots){$entry.vm_id=[guid]::NewGuid().ToString();$entry.baseline_checkpoint_id=[guid]::NewGuid().ToString()}
 $filled=Join-Path $root 'filled.json';$example|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $filled -Encoding UTF8
 $entries=@($example.slots)
 Assert ($entries.Count -eq 2) 'The example file holds two slots'
 foreach($entry in $entries){
  $slot=Get-TestVmLabSlot ([guid]$entry.vm_id) $filled
  Assert ($slot.Slot -ceq $entry.slot -and $slot.GuestComputerName -ceq 'EXAMPLE-GUEST') "Slot $($slot.Slot) returns its pinned guest computer name"
 }

 foreach($case in @(
  @{Name='connected-adapter';Check='NetworkDisconnected';Change={$script:fx.Switch='fixture-isolated'}},
  @{Name='connected-baseline';Check='NetworkDisconnected';Change={$script:fx.BaselineSwitch='fixture-isolated'}},
  @{Name='wrong-parent';Check='BaselineParent';Change={$script:fx.Parent=[guid]::NewGuid()}},
  @{Name='broken-chain';Check='DiskChain';Change={$script:fx.BrokenLink="$disk\child.vhdx"}},
  @{Name='login-failed';Check='GuestLogin';Change={$script:fx.LoginThrows=$true}},
  @{Name='leftover-guestroot';Check='GuestRootAbsent';Change={$script:fx.Guest.GuestRootPresent=$true}},
  @{Name='host-exception';Check='VmIdentity';Change={$script:fx.GetVmThrows=$true}}
 )){
  $r=Invoke-Case $case.Name $case.Change
  Assert ($r.Result -eq $false -and $r.Evidence.Passed -eq $false -and $r.Evidence.FailedCheck -eq $case.Check) "$($case.Name) returns false at $($case.Check)"
 }

 # The guest probe reads only. Run it locally on a present and an absent folder.
 $probe=Get-TestVmGuestInventoryProbe
 Assert ((& $probe $root).GuestRootPresent -eq $true -and (& $probe (Join-Path $root 'absent')).GuestRootPresent -eq $false) 'Guest probe reports GuestRoot presence'

 # The real engine path: the verifier crosses the job boundary as text and fails closed at Get-VM.
 $slots=Join-Path $root 'slots.json'
 @{version=1;host_id=$env:COMPUTERNAME;guest_user='lab-admin';slots=@(@{slot='09';vm_id=[string]$vmId;vm_name='narya-lab-fixture';baseline_checkpoint_id=[string]$baselineId;baseline_checkpoint_name='clean-fixture';guest_computer_name=$null})}|ConvertTo-Json -Depth 4|Set-Content -LiteralPath $slots -Encoding UTF8
 $verifier=New-TestVmStandardBaselineVerifier -VmId $vmId -SlotsPath $slots
 $jobArtifacts=Join-Path $root 'job';New-Item -ItemType Directory -Path $jobArtifacts|Out-Null
 $context=@{VmId=$vmId;VmName='narya-lab-fixture';CheckpointId=$baselineId;CheckpointName='clean-fixture';GuestRoot=$guestRoot;ArtifactsPath=$jobArtifacts;Token='fixture-token'}
 $denied=$false;try{Invoke-TestVmBaselineVerification $verifier $context 120}catch{$denied=$true}
 Assert $denied 'Engine refuses a verifier result that is not true'
 $files=@(Get-ChildItem -LiteralPath $jobArtifacts -Filter 'baseline-verification-*.json')
 Assert ($files.Count -eq 1) 'Job writes evidence into Context.ArtifactsPath'
 $evidence=Get-Content -LiteralPath $files[0].FullName -Raw
 Assert (($evidence|ConvertFrom-Json).FailedCheck -eq 'VmIdentity' -and $evidence -notmatch 'fixture-token') 'Job evidence names the failed check and holds no token'

 $denied=$false;try{New-TestVmStandardBaselineVerifier -VmId ([guid]::NewGuid()) -SlotsPath $slots|Out-Null}catch{$denied=$true}
 Assert $denied 'Unknown VM gets no standard verifier'
 Write-Host 'PASS standard baseline verifier: pass, unpinned name, unstarted placeholder GuestRoot, pinned slot names, parent, chain, login, GuestRoot, exception, evidence, job boundary'
} finally {
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-baseline-verifier-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
