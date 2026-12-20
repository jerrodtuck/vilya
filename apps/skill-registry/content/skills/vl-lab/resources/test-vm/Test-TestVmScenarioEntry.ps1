# Focused check (#402): the scenario Invoke-Command must pass the selected entry into the guest.
# It runs the real transport block and the real guest parameter block locally. No VM, session or lease is used.
$ErrorActionPreference='Stop'
function Assert($condition,$message){if(-not $condition){Write-Host "FAIL $message";throw $message}}
$root=Join-Path $env:TEMP ('vilya-scenario-entry-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
try {
    $tokens=$null;$errors=$null
    $transport=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'TestVm.Transport.ps1'),[ref]$tokens,[ref]$errors)
    Assert ($errors.Count -eq 0) 'TestVm.Transport.ps1 parses'
    $scenarioCalls=@($transport.FindAll({param($node)
        $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-Command' -and
        @($node.CommandElements|Where-Object {$_ -is [Management.Automation.Language.ScriptBlockExpressionAst] -and $_.ScriptBlock.ParamBlock -and
            (@($_.ScriptBlock.ParamBlock.Parameters|ForEach-Object {$_.Name.VariablePath.UserPath}) -join ',') -eq 'root,seconds,entry'}).Count -eq 1},$true))
    Assert ($scenarioCalls.Count -eq 1) 'exactly one scenario Invoke-Command with param($root,$seconds,$entry)'

    # Fake guest-tools.ps1: the real guest parameter block, then report the bound entry.
    $guest=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'TestVm.Guest.ps1'),[ref]$tokens,[ref]$errors)
    Assert ($errors.Count -eq 0) 'TestVm.Guest.ps1 parses'
    $fake=$guest.ParamBlock.Extent.Text+"`r`n"+'[pscustomobject]@{BoundEntry=$GuestEntryScenarioFile}|ConvertTo-Json -Compress'
    [IO.File]::WriteAllText((Join-Path $root 'guest-tools.ps1'),$fake)

    # Local stand-in for the remote call: bind -ArgumentList to the block exactly as remoting does.
    function Invoke-Command {param($Session,[object[]]$ArgumentList,[scriptblock]$ScriptBlock) & $ScriptBlock @ArgumentList}
    $session='local-fake';$c=@{GuestRoot=$root};$timeoutSeconds=60
    foreach ($entry in @('scenario.ps1','continuation.ps1')) {
        # A remote session uses the default Continue preference, so child stderr does not throw there.
        $ErrorActionPreference='Continue'
        $result=& ([scriptblock]::Create($scenarioCalls[0].Extent.Text))
        $ErrorActionPreference='Stop'
        Assert (-not ($result -is [hashtable] -and $result.ContainsKey('TestVmFailure'))) "guest child accepted the arguments for $entry"
        Assert ($result.BoundEntry -ceq $entry) "guest bound -ScenarioFile $entry (got '$($result.BoundEntry)')"
        Write-Host "PASS guest receives $entry"
    }
} finally {
    $full=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
    if ($full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-scenario-entry-*') {Remove-Item -LiteralPath $full -Recurse -Force}
}
