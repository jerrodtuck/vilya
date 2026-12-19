[CmdletBinding()]
param([Parameter(Mandatory)][guid]$VmId,[Parameter(Mandatory)][guid]$BaselineCheckpointId,[Parameter(Mandatory)][string]$ReservationPath,[Parameter(Mandatory)][string]$Token,[Parameter(Mandatory)][long]$Generation,
[Parameter(Mandatory)][string]$OwnerRepo,[Parameter(Mandatory)][string]$Issue,[Parameter(Mandatory)][string]$Session,[Parameter(Mandatory)][string]$Run,
[Parameter(Mandatory)][string]$ReconciliationPath,[Parameter(Mandatory)][string]$ApprovedRecordHash,[Parameter(Mandatory)][string]$ApprovedAuthorityRef,
[Parameter(Mandatory)][datetime]$ExpiresUtc,[Parameter(Mandatory)][hashtable]$Context,[Parameter(Mandatory)][scriptblock]$VerifyBaseline,[ValidateRange(1,86400)][int]$TimeoutSeconds=300)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
Resume-TestVmReturn @PSBoundParameters
