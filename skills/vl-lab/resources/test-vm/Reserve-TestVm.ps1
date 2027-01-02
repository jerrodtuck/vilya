[CmdletBinding()]
param([Parameter(Mandatory)][guid]$VmId,[Parameter(Mandatory)][guid]$BaselineCheckpointId,[Parameter(Mandatory)][string]$OwnerRepo,[Parameter(Mandatory)][string]$Issue,[Parameter(Mandatory)][string]$Session,[Parameter(Mandatory)][string]$Run,[Parameter(Mandatory)][datetime]$ExpiresUtc)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
$null=Assert-TestVmLabSettingsChecked
Assert-TestVmHostRight
New-TestVmReservation @PSBoundParameters
