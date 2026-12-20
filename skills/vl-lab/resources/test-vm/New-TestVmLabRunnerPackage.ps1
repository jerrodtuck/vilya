[CmdletBinding()]
param([Parameter(Mandatory)][string]$Destination,[string[]]$ApprovedJobDirectories=@())
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.LabAdmission.ps1"
$destinationFull=[IO.Path]::GetFullPath($Destination)
if(Test-Path -LiteralPath $destinationFull){throw 'Package destination must not exist.'}
$inputs=@()
foreach($directory in $ApprovedJobDirectories){
 $dir=Get-Item -LiteralPath $directory -Force
 if(-not $dir.PSIsContainer -or $dir.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'A real approved job directory is required.'}
 $job=Get-Content -LiteralPath (Join-Path $dir.FullName 'job.json') -Raw|ConvertFrom-Json
 if($job.JobId -cnotmatch '^[a-z0-9][a-z0-9-]{0,47}$' -or $job.Route -cne 'IndependentlyPermittedSession' -or $job.PriorDeniedCapability -isnot [bool] -or $job.PriorDeniedCapability -or -not $job.AuthorityRef -or -not $job.PolicyRouteRef){throw 'Independently permitted approved job metadata is required.'}
 if($job.JobId -ceq 'host-readiness' -or @($inputs|ForEach-Object {$_.Id}) -contains $job.JobId){throw 'Duplicate or reserved job ID.'}
 foreach($member in $job.Files){Assert-TestVmLabRelative $member.Path;$file=Get-Item -LiteralPath (Join-Path $dir.FullName $member.Path) -Force;if($file.Attributes -band [IO.FileAttributes]::ReparsePoint -or $file.Length -ne $member.Length -or (Get-FileHash $file.FullName).Hash -ine $member.SHA256){throw 'Job member differs from its approved manifest.'}}
 $inputs+=@{Id=$job.JobId;Directory=$dir.FullName}
}
$null=New-Item -ItemType Directory -Path $destinationFull
$null=New-Item -ItemType Directory -Path (Join-Path $destinationFull 'engine')
$null=New-Item -ItemType Directory -Path (Join-Path $destinationFull 'jobs')
foreach($file in Get-ChildItem -LiteralPath $PSScriptRoot -File|Where-Object {$_.Name -like 'TestVm.*.ps1' -or $_.Name -like '*TestVm*.ps1' -or $_.Name -eq 'TestVm.Session.Native.cs'}){Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $destinationFull 'engine')}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'LAB-RUNNER-SETUP.md') -Destination (Join-Path $destinationFull 'LAB-RUNNER-SETUP.md')
foreach($jobInput in $inputs){Copy-Item -LiteralPath $jobInput.Directory -Destination (Join-Path $destinationFull ('jobs\'+$jobInput.Id)) -Recurse}
$readyDirectory=Join-Path $destinationFull 'jobs\host-readiness'
$null=New-Item -ItemType Directory -Path $readyDirectory
$ready=@{Version=1;JobId='host-readiness';Route='HostReadiness';AuthorityRef='Operator-approved one-time lab runner setup verification';PolicyRouteRef='Host-only fixture and local credential binding verification; no guest authentication';PriorDeniedCapability=$false;Files=@()}
[IO.File]::WriteAllText((Join-Path $readyDirectory 'job.json'),($ready|ConvertTo-Json -Depth 4),[Text.UTF8Encoding]::new($false))
$inputs+=@{Id='host-readiness';Directory=$readyDirectory}
$members=@(Get-ChildItem -LiteralPath $destinationFull -Recurse -File|ForEach-Object {@{Path=$_.FullName.Substring($destinationFull.Length+1).Replace('\','/');Length=[long]$_.Length;SHA256=(Get-FileHash $_.FullName).Hash}})
$manifest=@{Version=1;Files=$members;Jobs=@($inputs|ForEach-Object {$_.Id})}
$manifestPath=Join-Path $destinationFull 'package.json'
[IO.File]::WriteAllText($manifestPath,($manifest|ConvertTo-Json -Depth 8),[Text.UTF8Encoding]::new($false))
[pscustomobject]@{Disposition='PackagedNotInstalled';PackagePath=$destinationFull;ApprovedPackageHash=(Get-FileHash $manifestPath).Hash;Files=$members.Count;Jobs=$inputs.Count;VmActions=0}
