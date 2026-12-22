<# Operator reset of one shared lab slot (#429). See README.md, section "Operator reset".
   Only the operator runs this file, directly at an interactive elevated Windows PowerShell console.
   A session plan, a scenario or a worker script never calls it. The command refuses that call. #>
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^[0-9]{2}$')][string]$Slot,[switch]$Force)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
. "$PSScriptRoot\TestVm.BaselineVerifier.ps1"
. "$PSScriptRoot\TestVm.SlotReset.ps1"
try {
 $null=Invoke-TestVmSlotReset -Slot $Slot -Force:$Force
 exit 0
} catch {
 Write-Host "Reset-LabSlot: $($_.Exception.Message)" -ForegroundColor Red
 exit 1
}
