param([string]$PayloadPath, [string]$ResultsPath, [string]$SecretsPath)
# Example lab scenario (#430): install the one installer in the payload folder silently and record the result.
# The lab return then restores the baseline, so the guest loses the installed program again.
# Payload folder: exactly one .msi or .exe. Optional args.txt with the silent switches on one line.
# Defaults: /qn for an .msi, /quiet for an .exe.
# Results: result.json, installed-programs.json and, for an .msi, install.log. Exit code: the installer's exit code.
$ErrorActionPreference = 'Stop'
$installer = @(Get-ChildItem -LiteralPath $PayloadPath -File | Where-Object { $_.Extension -in '.msi', '.exe' })
if ($installer.Count -ne 1) { throw "Put exactly one .msi or .exe in the payload folder (found $($installer.Count))." }
$installer = $installer[0]
$argsFile = Join-Path $PayloadPath 'args.txt'
$extra = if (Test-Path -LiteralPath $argsFile) { (Get-Content -LiteralPath $argsFile -Raw).Trim() } else { '' }
$log = Join-Path $ResultsPath 'install.log'
if ($installer.Extension -eq '.msi') {
    if (-not $extra) { $extra = '/qn' }
    $p = Start-Process msiexec.exe -ArgumentList "/i `"$($installer.FullName)`" $extra /l*v `"$log`"" -Wait -PassThru
} else {
    if (-not $extra) { $extra = '/quiet' }
    $p = Start-Process -FilePath $installer.FullName -ArgumentList $extra -Wait -PassThru
}
$installed = @(Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName } |
    Select-Object DisplayName, DisplayVersion, Publisher, InstallDate)
[ordered]@{ Installer = $installer.Name; Arguments = $extra; ExitCode = $p.ExitCode; Utc = [datetime]::UtcNow.ToString('o') } |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $ResultsPath 'result.json') -Encoding UTF8
ConvertTo-Json -InputObject $installed -Depth 3 | Set-Content -LiteralPath (Join-Path $ResultsPath 'installed-programs.json') -Encoding UTF8
exit $p.ExitCode
