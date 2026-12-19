[CmdletBinding()]
param([Parameter(Mandatory)][guid]$VmId,[Parameter(Mandatory)][guid]$BaselineCheckpointId,[Parameter(Mandatory)][string]$ReservationPath,[Parameter(Mandatory)][string]$Token,[Parameter(Mandatory)][long]$Generation,[Parameter(Mandatory)][hashtable]$Context,[Parameter(Mandatory)][scriptblock]$VerifyBaseline,[int]$TimeoutSeconds=300)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
Complete-TestVmReservation @PSBoundParameters
