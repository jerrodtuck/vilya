[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][guid]$VmId,[Parameter(Mandatory)][guid]$BaselineCheckpointId,[Parameter(Mandatory)][string]$ReservationPath,[Parameter(Mandatory)][string]$Token,[Parameter(Mandatory)][long]$Generation,[Parameter(Mandatory)][string]$RunCheckpointName)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
$m=Enter-TestVmLock $VmId
try {
 $null=Assert-TestVmGrant $VmId $ReservationPath $Token $Generation $BaselineCheckpointId
 Assert-TestVmAdministrator
 $vm=Get-VM -Id $VmId
 if(@(Get-VMSnapshot -VM $vm | Where-Object {$_.Name -ceq $RunCheckpointName}).Count){throw 'Checkpoint exists; replacement prohibited.'}
 if(-not @(Get-VMSnapshot -VM $vm | Where-Object {$_.Id -eq $BaselineCheckpointId}).Count){throw 'Baseline missing.'}
 if($PSCmdlet.ShouldProcess([string]$VmId,'Create per-run checkpoint')){Checkpoint-VM -VM $vm -SnapshotName $RunCheckpointName}
} finally {$m.ReleaseMutex();$m.Dispose()}
