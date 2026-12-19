# Execute the actual transport argument expression and actual guest parameter ABI locally.
# The fixture has no guest/product body; no VM or remote session is accessed.
$ErrorActionPreference='Stop'
$root=Join-Path $env:TEMP ('vilya-entry-bind-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
try{
 $tokens=$null;$errors=$null
 $transport=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'TestVm.Transport.ps1'),[ref]$tokens,[ref]$errors)
 if($errors.Count){throw 'Transport syntax failed.'}
 $calls=@($transport.FindAll({param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-Command'},$true))
 $selected=@(foreach($call in $calls){foreach($element in $call.CommandElements){if($element -is [Management.Automation.Language.ScriptBlockExpressionAst] -and ($element.ScriptBlock.ParamBlock.Parameters.Name.VariablePath.UserPath -join ',') -eq 'root,seconds,entry'){$call}}})
 if($selected.Count -ne 1){throw 'Exactly one fixed transport execution boundary required.'}
 $guest=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot 'TestVm.Guest.ps1'),[ref]$tokens,[ref]$errors)
 if($errors.Count){throw 'Guest ABI syntax failed.'}
 $fixture=$guest.ParamBlock.Extent.Text+"`n"+'[pscustomobject]@{BoundEntry=$GuestEntryScenarioFile}|ConvertTo-Json -Compress'
 [IO.File]::WriteAllText((Join-Path $root 'guest-tools.ps1'),$fixture)
 function Invoke-Command {param($Session,[object[]]$ArgumentList,[scriptblock]$ScriptBlock) & $ScriptBlock @ArgumentList}
 $session='local-fixture';$c=@{GuestRoot=$root};$timeoutSeconds=20
 foreach($entry in @('scenario.ps1','continuation.ps1')){
  $result=& ([scriptblock]::Create($selected[0].Extent.Text))
  if($result.BoundEntry -cne $entry){throw 'Selected fixed guest entry did not survive native transport binding.'}
  Write-Host "PASS native fixed entry $entry"
 }
}finally{
 $full=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $full -Leaf) -like 'vilya-entry-bind-*'){Remove-Item -LiteralPath $full -Recurse -Force}
}
