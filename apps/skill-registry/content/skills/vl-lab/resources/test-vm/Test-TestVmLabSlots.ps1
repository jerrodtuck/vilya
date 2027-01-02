# Read-only host check (#402, #500): each slot of the lab settings exists on this host with its approved baseline.
# It calls only Get-VM, Get-VMSnapshot and Get-VMNetworkAdapter. It does not start, stop, restore or change any VM, lease or credential.
# When each slot passes, it writes one state record next to the settings file (lab-slots.checked.json).
# -Record prints slot numbers only, with no ID and no name, for the owning issue.
param([string]$SlotsPath,[switch]$Record)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.BaselineVerifier.ps1"
if(-not $SlotsPath){$SlotsPath=Get-TestVmLabSettingsPath}
if(-not (Test-Path -LiteralPath $SlotsPath -PathType Leaf)){Write-Host 'SKIP no lab settings on this computer';exit 0}
try{$settings=Read-TestVmLabSettings $SlotsPath -AnyHost}catch{Write-Host "FAIL $($_.Exception.Message)";exit 1}
$data=$settings.Data
if($data.host_id -cne $env:COMPUTERNAME){
 if($Record){Write-Host 'SKIP the lab settings name a different computer'}else{Write-Host "SKIP lab slots belong to host $($data.host_id), not $env:COMPUTERNAME"}
 exit 0
}
$failed=0
foreach($entry in $data.slots){
 $slot=Get-TestVmLabSlot ([guid]$entry.vm_id) $settings.Path
 $vm=@(Get-VM -Id $slot.VmId -ErrorAction SilentlyContinue)
 $baseline=@(if($vm.Count -eq 1){Get-VMSnapshot -VM $vm[0]|Where-Object {[string]$_.Id -eq [string]$slot.BaselineCheckpointId}})
 $ok=$vm.Count -eq 1 -and $vm[0].Name -ceq $slot.VmName -and $baseline.Count -eq 1 -and $baseline[0].Name -ceq $slot.BaselineCheckpointName
 $parent=if($vm.Count -eq 1 -and [string]$vm[0].ParentSnapshotId -eq [string]$slot.BaselineCheckpointId){'at baseline'}else{'not at baseline (informational)'}
 # A restore of a baseline with a connected adapter connects the slot again (#436).
 if($baseline.Count -eq 1 -and @(Get-VMNetworkAdapter -VMSnapshot $baseline[0]|Where-Object {$_.SwitchName}).Count){$ok=$false;$parent+='; FAIL: the baseline has a connected network adapter'}
 $label=if($Record){"slot $($slot.Slot):"}else{"slot $($slot.Slot) $($slot.VmName) $($slot.VmId):"}
 Write-Host ('{0} {1} VM {2}, baseline {3}; current parent {4}' -f $(if($ok){'PASS'}else{'FAIL'}),$label,$(if($vm.Count -eq 1){'found'}else{'missing'}),$(if($baseline.Count -eq 1){'found'}else{'missing'}),$parent)
 if(-not $ok){$failed++}
}
if(-not $failed -and (Get-TestVmLabSettingsEvidence $settings.Path).settings_sha256 -ne $settings.Sha256){Write-Host 'FAIL the settings file changed during the check; run it again';$failed++}
if(-not $failed){Write-TestVmLabCheckRecord $settings.Path $settings.Sha256}
Write-Host "Settings SHA-256: $($settings.Sha256)"
if($Record){
 Write-Host ('Free-space minimum: Reserve {0} GB, return {1} GB' -f (Get-TestVmFreeSpaceMinimum Reserve $settings.Path).MinimumGB,(Get-TestVmFreeSpaceMinimum Return $settings.Path).MinimumGB)
 Write-Host "Guest user set: $(if([string]$data.guest_user){'yes'}else{'no'})"
}else{Write-Host "Settings file: $($settings.Path)"}
if($failed){Write-Host 'No state record was written.';exit 1}
Write-Host 'Each slot passed; the state record is written.'
