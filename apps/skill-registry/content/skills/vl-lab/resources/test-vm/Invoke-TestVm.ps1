<# Optional Windows PowerShell runner. See README.md for the scenario contract and safety limits. #>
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
    [Parameter(Mandatory)][switch]$GuestOnly,
    [string]$NetworkRequest
)
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.Transport.ps1"
. "$PSScriptRoot\TestVm.Runner.ps1"
$null=Assert-TestVmLabSettingsChecked
Assert-TestVmHostRight # Before the try: its catch hides the message.
try {
    $result = Invoke-TestVmRun @PSBoundParameters
    if ($result) { $result | Select-Object RunId,TestExitCode,ExitCode,Export,Cleanup,Clean; exit $result.ExitCode }
    exit 0
} catch {
    # The path refusal holds only the measured length and the limit, so the caller gets it as it is (#427).
    if (([string]$_.Exception.Message).StartsWith('Artifacts path refused:')) { Write-Error -Message $_.Exception.Message -ErrorId TestVmArtifactsPathRefused; exit 1 }
    # The same for a network refusal: a fixed engine text with no value of the lab (#436).
    if (([string]$_.Exception.Message).StartsWith('Network request refused:')) { Write-Error -Message $_.Exception.Message -ErrorId TestVmNetworkRequestRefused; exit 1 }
    $class=$_.Exception.GetType().Name
    if($class -notin @('RuntimeException','MethodInvocationException','ParameterBindingException','CommandNotFoundException','InvalidOperationException')){$class='Other'}
    $code=Get-TestVmFailureCode $_.Exception
    Write-Error -Message "Runner failure phase=EntryBoundary class=$class code=$code. Raw exception details suppressed; preserve existing stage evidence." -ErrorId TestVmEntryFailure
    exit 1
}
