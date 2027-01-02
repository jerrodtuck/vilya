# The installer example examples/installer/scenario.ps1 with fake installers (#430), test L10.
# It runs locally in a temporary folder. No VM, no lease file and no elevation.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$script:passed = 0
function Assert($condition, $message) { if (-not $condition) { Write-Host "FAIL $message"; throw $message }; $script:passed++ }
$examplePath = Join-Path $PSScriptRoot 'examples\installer\scenario.ps1'
Assert (Test-Path -LiteralPath $examplePath -PathType Leaf) 'examples\installer\scenario.ps1 exists in the engine folder'
$root = Join-Path $env:TEMP ('vilya-example-test-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $root | Out-Null
try {
    # L10 The example scenario with fake installers: exit code, files, and the silent switches by detected installer type (#430 live run 1).
    # Marker = text compiled into the fake (a .NET string constant, stored as UTF-16); Tail = ASCII bytes appended after the program.
    $psExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $cases = @(
        @{ Name = 'plain-0'; Exit = 0; Marker = ''; Tail = ''; ArgsTxt = $null; Type = 'Other EXE'; Arguments = '/quiet'; Source = 'default for Other EXE' }
        @{ Name = 'plain-5'; Exit = 5; Marker = ''; Tail = ''; ArgsTxt = $null; Type = 'Other EXE'; Arguments = '/quiet'; Source = 'default for Other EXE' }
        @{ Name = 'inno'; Exit = 0; Marker = 'Inno Setup Setup Data (6.2.0)'; Tail = ''; ArgsTxt = $null; Type = 'Inno Setup'; Arguments = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'; Source = 'default for Inno Setup' }
        @{ Name = 'nsis'; Exit = 0; Marker = ''; Tail = 'Nullsoft Install System v3.08'; ArgsTxt = $null; Type = 'NSIS'; Arguments = '/S'; Source = 'default for NSIS' }
        @{ Name = 'empty-args'; Exit = 0; Marker = ''; Tail = ''; ArgsTxt = ''; Type = 'Other EXE'; Arguments = '/quiet'; Source = 'default for Other EXE' }
        @{ Name = 'inno-args'; Exit = 0; Marker = 'Inno Setup Setup Data (6.2.0)'; Tail = ''; ArgsTxt = '/SILENT /DIR=C:\Example'; Type = 'Inno Setup'; Arguments = '/SILENT /DIR=C:\Example'; Source = 'args.txt' }
    )
    foreach ($c in $cases) {
        $case = Join-Path $root "example-$($c.Name)"
        $casePayload = Join-Path $case 'payload'; $caseResults = Join-Path $case 'results'
        New-Item -ItemType Directory -Path $casePayload, $caseResults | Out-Null
        $fake = Join-Path $casePayload 'fake-setup.exe'
        $class = 'FakeInstaller' + ($c.Name -replace '\W', '')
        Add-Type -TypeDefinition "public static class $class { public const string Marker = `"$($c.Marker)`"; public static int Main(string[] a) { return $($c.Exit); } }" -OutputAssembly $fake -OutputType ConsoleApplication
        if ($c.Tail) { $tail = [Text.Encoding]::ASCII.GetBytes($c.Tail); $s = [IO.File]::Open($fake, 'Append'); try { $s.Write($tail, 0, $tail.Length) } finally { $s.Dispose() } }
        if ($null -ne $c.ArgsTxt) { [IO.File]::WriteAllText((Join-Path $casePayload 'args.txt'), $c.ArgsTxt) }
        & $psExe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $examplePath -PayloadPath $casePayload -ResultsPath $caseResults -SecretsPath (Join-Path $case 'none.clixml')
        $scenarioExit = $LASTEXITCODE
        Assert ($scenarioExit -eq $c.Exit) "L10 $($c.Name): the scenario exits with the installer exit code $($c.Exit) (got $scenarioExit)"
        $resultJson = Get-Content -LiteralPath (Join-Path $caseResults 'result.json') -Raw | ConvertFrom-Json
        Assert ($resultJson.Installer -eq 'fake-setup.exe' -and $resultJson.ExitCode -eq $c.Exit) "L10 $($c.Name): result.json records the installer and exit code"
        Assert ($resultJson.InstallerType -eq $c.Type -and $resultJson.Arguments -eq $c.Arguments -and $resultJson.ArgumentsSource -eq $c.Source) "L10 $($c.Name): result.json records type '$($c.Type)', switches '$($c.Arguments)' from '$($c.Source)' (got '$($resultJson.InstallerType)', '$($resultJson.Arguments)', '$($resultJson.ArgumentsSource)')"
        Assert (Test-Path -LiteralPath (Join-Path $caseResults 'installed-programs.json') -PathType Leaf) "L10 $($c.Name): installed-programs.json is written"
        $null = Get-Content -LiteralPath (Join-Path $caseResults 'installed-programs.json') -Raw | ConvertFrom-Json
    }
    $empty = Join-Path $root 'example-empty'; New-Item -ItemType Directory -Path (Join-Path $empty 'payload'), (Join-Path $empty 'results') | Out-Null
    # Windows PowerShell 5.1 turns child stderr into an error record; with Stop that would end this test instead of the check.
    $ErrorActionPreference = 'Continue'
    $errorText = & $psExe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $examplePath -PayloadPath (Join-Path $empty 'payload') -ResultsPath (Join-Path $empty 'results') -SecretsPath 'none' 2>&1 | Out-String -Width 8192
    $emptyExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    Assert ($emptyExit -ne 0 -and $errorText -match 'Put exactly one \.msi or \.exe in the payload folder \(found 0\)\.') 'L10 an empty payload folder fails with its own message'
    Write-Host 'PASS L10 the example scenario picks silent switches by installer type and records the result and exit code'

    Write-Host "Test-TestVmInstallerExample: all checks passed ($script:passed assertions)."
} finally {
    $full = [IO.Path]::GetFullPath($root); $temp = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') + '\'
    if ($full.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-example-test-*') { Remove-Item -LiteralPath $full -Recurse -Force }
}
