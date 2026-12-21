[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][guid]$VmId,[Parameter(Mandatory)][guid]$BaselineCheckpointId,[Parameter(Mandatory)][string]$ReservationPath,[Parameter(Mandatory)][string]$Token,[Parameter(Mandatory)][long]$Generation,[Parameter(Mandatory)][string]$RunCheckpointName)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
$m=Enter-TestVmLock $VmId
try {
 # Creates the run checkpoint and records its ID and name in the lease, so the checked return can remove it (#424).
 New-TestVmRunCheckpointLocked -VmId $VmId -BaselineCheckpointId $BaselineCheckpointId -ReservationPath $ReservationPath -Token $Token -Generation $Generation -RunCheckpointName $RunCheckpointName -Cmdlet $PSCmdlet
} finally {$m.ReleaseMutex();$m.Dispose()}
