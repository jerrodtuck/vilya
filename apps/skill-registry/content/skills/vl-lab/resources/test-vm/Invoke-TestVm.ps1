<# Optional elevated Windows PowerShell runner. See README.md for the scenario contract and safety limits. #>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$ScenarioPath,
    [Parameter(Mandatory)][string]$PayloadPath,
    [Parameter(Mandatory)][string]$CheckpointName,
    [string]$VmName = 'narya-test-windows11',
    [guid]$VmId = [guid]::Empty,
    [string]$NamePrefix = 'narya-test-',
    [ValidateSet('BeforeAndAfter','Before','Never')][string]$ResetPolicy = 'Before',
    [switch]$KeepOnFailure,
    [string]$CredentialPath,
    [pscredential]$Credential,
    [hashtable]$Secrets = @{},
    [Parameter(Mandatory)][string]$ArtifactsPath,
    [string]$BuildId = 'unspecified',
    [ValidateRange(1,86400)][int]$BootTimeoutSeconds = 180,
    [ValidateRange(1,86400)][int]$ScenarioTimeoutSeconds = 1800,
    [ValidateRange(1,86400)][int]$OperationTimeoutSeconds = 300,
    [Parameter(Mandatory)][string]$ReservationPath,
    [Parameter(Mandatory)][string]$Token,
    [Parameter(Mandatory)][long]$Generation,
    [Parameter(Mandatory)][scriptblock]$VerifyBaseline,
    [Parameter(Mandatory)][switch]$GuestOnly
)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
try {
    $result = Invoke-TestVmRun @PSBoundParameters
    if ($result) { $result | Select-Object RunId,TestExitCode,ExitCode,Export,Cleanup,Clean; exit $result.ExitCode }
    exit 0
} catch { Write-Error 'Runner preflight/evidence failed (details suppressed). Check paths, elevation, baseline, lock and secure credentials.'; exit 1 }
