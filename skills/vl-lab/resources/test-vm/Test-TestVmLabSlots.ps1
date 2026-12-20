# Read-only host check (#402): each slot in lab-slots.json exists on this host with its approved baseline.
# It calls only Get-VM and Get-VMSnapshot. It does not start, stop, restore or change any VM, lease or credential.
param([string]$SlotsPath=(Join-Path $PSScriptRoot 'lab-slots.json'))
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.BaselineVerifier.ps1"
$data=Get-Content -LiteralPath $SlotsPath -Raw|ConvertFrom-Json
if($data.host_id -cne $env:COMPUTERNAME){Write-Host "SKIP lab slots belong to host $($data.host_id), not $env:COMPUTERNAME";exit 0}
$failed=0
foreach($entry in $data.slots){
 $slot=Get-TestVmLabSlot ([guid]$entry.vm_id) $SlotsPath
 $vm=@(Get-VM -Id $slot.VmId -ErrorAction SilentlyContinue)
 $baseline=@(if($vm.Count -eq 1){Get-VMSnapshot -VM $vm[0]|Where-Object {[string]$_.Id -eq [string]$slot.BaselineCheckpointId}})
 $ok=$vm.Count -eq 1 -and $vm[0].Name -ceq $slot.VmName -and $baseline.Count -eq 1 -and $baseline[0].Name -ceq $slot.BaselineCheckpointName
 $parent=if($vm.Count -eq 1 -and [string]$vm[0].ParentSnapshotId -eq [string]$slot.BaselineCheckpointId){'at baseline'}else{'not at baseline (informational)'}
 Write-Host ('{0} slot {1} {2} {3}: VM {4}, baseline {5}; current parent {6}' -f $(if($ok){'PASS'}else{'FAIL'}),$slot.Slot,$slot.VmName,$slot.VmId,$(if($vm.Count -eq 1){'found'}else{'missing'}),$(if($baseline.Count -eq 1){'found'}else{'missing'}),$parent)
 if(-not $ok){$failed++}
}
if($failed){exit 1}
