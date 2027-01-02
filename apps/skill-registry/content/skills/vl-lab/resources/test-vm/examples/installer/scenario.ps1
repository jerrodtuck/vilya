param([string]$PayloadPath, [string]$ResultsPath, [string]$SecretsPath)
# Example lab scenario (#430): install the one installer in the payload folder silently and record the result.
# The lab return then restores the baseline, so the guest loses the installed program again.
# Payload folder: exactly one .msi or .exe. Optional args.txt with the silent switches on one line.
# Silent switches depend on the installer type. Common ones:
#   Inno Setup  /VERYSILENT /SUPPRESSMSGBOXES /NORESTART
#   NSIS        /S
#   MSI         /qn
# Put the right switches in args.txt. An installer that opens a window waits for a click that never comes.
# Without args.txt: an .msi gets /qn; an .exe with an Inno Setup or NSIS marker string gets that type's switches;
# any other .exe gets /quiet.
# Results: result.json (installer, detected type, switches and their source, exit code), installed-programs.json
# and, for an .msi, install.log. Exit code: the installer's exit code.
$ErrorActionPreference = 'Stop'

# The installer type from a marker string in the file (ASCII or UTF-16LE), read in chunks so a large file is not loaded whole.
function Get-InstallerType([IO.FileInfo]$File) {
    if ($File.Extension -eq '.msi') { return 'MSI' }
    $latin1 = [Text.Encoding]::GetEncoding(28591)
    $markers = [ordered]@{ 'Inno Setup' = 'Inno Setup'; 'NullsoftInst' = 'NSIS'; 'Nullsoft Install System' = 'NSIS' }
    $patterns = foreach ($m in $markers.GetEnumerator()) {
        [pscustomobject]@{ Type = $m.Value; Text = $m.Key }
        [pscustomobject]@{ Type = $m.Value; Text = $latin1.GetString([Text.Encoding]::Unicode.GetBytes($m.Key)) }
    }
    $buffer = New-Object byte[] (1MB); $carry = ''
    $stream = [IO.File]::OpenRead($File.FullName)
    try {
        while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $text = $carry + $latin1.GetString($buffer, 0, $read)
            foreach ($p in $patterns) { if ($text.IndexOf($p.Text, [StringComparison]::Ordinal) -ge 0) { return $p.Type } }
            $carry = $text.Substring([Math]::Max(0, $text.Length - 64))
        }
    } finally { $stream.Dispose() }
    'Other EXE'
}

$installer = @(Get-ChildItem -LiteralPath $PayloadPath -File | Where-Object { $_.Extension -in '.msi', '.exe' })
if ($installer.Count -ne 1) { throw "Put exactly one .msi or .exe in the payload folder (found $($installer.Count))." }
$installer = $installer[0]
$type = Get-InstallerType $installer
$defaults = @{ 'MSI' = '/qn'; 'Inno Setup' = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'; 'NSIS' = '/S'; 'Other EXE' = '/quiet' }
$argsFile = Join-Path $PayloadPath 'args.txt'
$extra = if (Test-Path -LiteralPath $argsFile) { "$(Get-Content -LiteralPath $argsFile -Raw)".Trim() } else { '' }
$source = 'args.txt'
if (-not $extra) { $extra = $defaults[$type]; $source = "default for $type" }
$log = Join-Path $ResultsPath 'install.log'
if ($type -eq 'MSI') {
    $p = Start-Process msiexec.exe -ArgumentList "/i `"$($installer.FullName)`" $extra /l*v `"$log`"" -Wait -PassThru
} else {
    $p = Start-Process -FilePath $installer.FullName -ArgumentList $extra -Wait -PassThru
}
$installed = @(Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName } |
    Select-Object DisplayName, DisplayVersion, Publisher, InstallDate)
[ordered]@{ Installer = $installer.Name; InstallerType = $type; Arguments = $extra; ArgumentsSource = $source; ExitCode = $p.ExitCode; Utc = [datetime]::UtcNow.ToString('o') } |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $ResultsPath 'result.json') -Encoding UTF8
ConvertTo-Json -InputObject $installed -Depth 3 | Set-Content -LiteralPath (Join-Path $ResultsPath 'installed-programs.json') -Encoding UTF8
exit $p.ExitCode
