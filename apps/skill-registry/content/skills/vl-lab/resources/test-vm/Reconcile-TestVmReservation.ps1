[CmdletBinding()]
param([Parameter(Mandatory)][guid]$VmId)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
Reconcile-TestVmReservation @PSBoundParameters
