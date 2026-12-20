# Explicit one-time administrator entry. ValidateOnly makes no changes.
[CmdletBinding(DefaultParameterSetName='Validate')]
param([Parameter(Mandatory)][string]$PackagePath,[Parameter(Mandatory)][string]$ApprovedPackageHash,
 [Parameter(Mandatory)][string]$CallerAccount,
 [Parameter(Mandatory,ParameterSetName='Validate')][switch]$ValidateOnly,
 [Parameter(Mandatory,ParameterSetName='Install')][switch]$Install,
 [Parameter(Mandatory,ParameterSetName='Install')][pscredential]$RunnerCredential,
 [Parameter(ParameterSetName='Install')][switch]$CreateDedicatedAccount,
 [Parameter(ParameterSetName='Install')][switch]$ResumePartialInstallation,
 [Parameter(ParameterSetName='Install')][string]$ExpectedExistingRunnerSid,
 [Parameter(ParameterSetName='Install')][string]$PreviousPackagePath,
 [Parameter(ParameterSetName='Install')][string]$ApprovedPreviousPackageHash)
$ErrorActionPreference='Stop'
if($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1){throw 'Use native Windows PowerShell 5.1.'}
$package=[IO.Path]::GetFullPath($PackagePath);$manifestPath=Join-Path $package 'package.json'
if($ApprovedPackageHash -notmatch '^[A-Fa-f0-9]{64}$' -or (Get-FileHash $manifestPath).Hash -ine $ApprovedPackageHash){throw 'Independently approved package digest mismatch.'}
$manifest=Get-Content $manifestPath -Raw|ConvertFrom-Json
if($manifest.Version -ne 1 -or -not @($manifest.Jobs).Count){throw 'Complete package with approved jobs required.'}
if(@(Get-ChildItem $package -Recurse -Force|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Package cannot contain reparse points.'}
$seen=@{}
foreach($m in $manifest.Files){
 if([IO.Path]::IsPathRooted($m.Path) -or $m.Path -match '[:\x00-\x1f]|(^|[\\/])\.\.([\\/]|$)'){throw 'Package member path rejected.'}
 $p=[IO.Path]::GetFullPath((Join-Path $package $m.Path))
 if(-not $p.StartsWith($package.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase) -or $seen.ContainsKey($p)){throw 'Escaped or duplicate package member.'};$seen[$p]=$true
 $f=Get-Item -LiteralPath $p -Force
 if($f.Length -ne $m.Length -or (Get-FileHash $p).Hash -ine $m.SHA256){throw 'Package member changed.'}
}
if(@(Get-ChildItem $package -Recurse -Force -File).Count -ne $seen.Count+1){throw 'Package inventory differs.'}
$requiredEngine=@('Invoke-TestVmLabDispatcher.ps1','Provision-TestVmLabRunner.ps1','Register-TestVmLabRunnerGuestCredential.ps1','Invoke-TestVmSession.ps1','TestVm.LabAdmission.ps1','TestVm.SessionPlan.ps1','TestVm.SessionIO.ps1','Test-TestVmLabAdmission.ps1','TestVm.Session.Native.cs','TestVm.LabSetup.Native.cs')
foreach($name in $requiredEngine){if(-not $seen.ContainsKey([IO.Path]::GetFullPath((Join-Path $package "engine\$name")))){throw 'Required fixed engine member missing.'}}
$jobIds=@{}
foreach($id in $manifest.Jobs){
 if($id -cnotmatch '^[a-z0-9][a-z0-9-]{0,47}$' -or $jobIds.ContainsKey($id)){throw 'Unique literal approved job ID required.'};$jobIds[$id]=$true
 $jobPath=Join-Path $package "jobs\$id\job.json"
 if(-not $seen.ContainsKey([IO.Path]::GetFullPath($jobPath))){throw 'Approved job is not in the package manifest.'}
 $job=Get-Content $jobPath -Raw|ConvertFrom-Json
 if($job.Version -ne 1 -or $job.JobId -cne $id -or $job.Route -notin @('HostReadiness','IndependentlyPermittedSession') -or $job.PriorDeniedCapability -isnot [bool] -or $job.PriorDeniedCapability -or -not $job.AuthorityRef -or -not $job.PolicyRouteRef){throw 'Job authority/route mismatch.'}
 if($job.Route -eq 'HostReadiness' -and ($id -cne 'host-readiness' -or @($job.Files).Count -ne 0)){throw 'Host readiness cannot contain executable job inputs.'}
}
$root=Join-Path $env:ProgramData 'NaryaLabRunner'
$installationExists=Test-Path -LiteralPath $root
$callerSid=([Security.Principal.NTAccount]::new($CallerAccount)).Translate([Security.Principal.SecurityIdentifier]).Value
if($ValidateOnly){[pscustomobject]@{Disposition='PackageValidatedNotInstalled';Files=$seen.Count;Jobs=@($manifest.Jobs).Count;Account='NaryaLabRunner';Destination=$root;InstallationExists=$installationExists;Changed=$false;VmActions=0};return}
if($installationExists -and -not $ResumePartialInstallation){throw 'Installed root already exists; explicit reconciliation required.'}
if($ResumePartialInstallation -and -not $installationExists){throw 'No partial installation exists to reconcile.'}
if(-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'One-time administrator setup is required.'}
if(-not $ResumePartialInstallation -and -not $CreateDedicatedAccount){throw 'Account creation must be explicitly selected.'}
if($ResumePartialInstallation -and $CreateDedicatedAccount){throw 'Resume must preserve the existing account, not create one.'}
$account="$env:COMPUTERNAME\NaryaLabRunner"
if($RunnerCredential.UserName -ine $account -or $RunnerCredential.Password.Length -eq 0){throw 'Provide a new dedicated local NaryaLabRunner credential.'}
if(Get-ScheduledTask -TaskName NaryaLabRunner -ErrorAction SilentlyContinue){throw 'Task already exists; do not replace it.'}
$user=Get-LocalUser -Name NaryaLabRunner -ErrorAction SilentlyContinue
if($ResumePartialInstallation){
 if(-not $user -or $ExpectedExistingRunnerSid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or $user.SID.Value -cne $ExpectedExistingRunnerSid -or -not $user.Enabled){throw 'Existing dedicated account identity differs; no changes made.'}
 if(@(Get-LocalGroupMember -SID 'S-1-5-32-544'|Where-Object {$_.SID.Value -ceq $ExpectedExistingRunnerSid}).Count -ne 1){throw 'Existing account is not the previously provisioned administrator.'}
 $oldManifestPath=Join-Path ([IO.Path]::GetFullPath($PreviousPackagePath)) 'package.json'
 if($ApprovedPreviousPackageHash -notmatch '^[A-Fa-f0-9]{64}$' -or (Get-FileHash $oldManifestPath).Hash -ine $ApprovedPreviousPackageHash){throw 'Previous approved package digest differs.'}
 $old=Get-Content $oldManifestPath -Raw|ConvertFrom-Json
 $existingFiles=@{}
 foreach($m in $old.Files){
  if([IO.Path]::IsPathRooted($m.Path) -or $m.Path -match '[:\x00-\x1f]|(^|[\\/])\.\.([\\/]|$)'){throw 'Previous package member rejected.'}
  $p=[IO.Path]::GetFullPath((Join-Path $root $m.Path));$existingFiles[$p]=$m
  if(-not(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-Item $p).Length -ne $m.Length -or (Get-FileHash $p).Hash -ine $m.SHA256){throw 'Partial installation differs from the previous frozen package.'}
 }
 if(@(Get-ChildItem $root -Recurse -Force|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Partial installation contains a reparse point.'}
 foreach($f in Get-ChildItem $root -Recurse -Force -File){if(-not $existingFiles.ContainsKey($f.FullName)){throw 'Unexpected partial-install file; preserve it and reconcile explicitly.'}}
 foreach($name in @('work','credentials','inbox')){if(Test-Path (Join-Path $root $name)){if(@(Get-ChildItem (Join-Path $root $name) -Force).Count){throw 'Partial runner already has state or credentials; automatic resume refused.'}}}
 . (Join-Path $package 'engine\TestVm.LabAdmission.ps1')
 $null=Assert-TestVmLabProtectedPath $root -Directory
}elseif($user){throw 'Dedicated account already exists; do not modify it implicitly.'}
# Read/enable only the existing administrator privilege; never grant a new right.
if(-not ('VilyaLabRestorePrivilege' -as [type])){Add-Type -Path (Join-Path $package 'engine\TestVm.LabSetup.Native.cs')}
if(-not [VilyaLabRestorePrivilege]::HasRestorePrivilege()){throw 'This administrator token lacks SeRestorePrivilege; no account or installation changes were made.'}
$probe=[VilyaLabRestorePrivilege]::EnableExisting();$probe.Dispose()
if(-not $ResumePartialInstallation){
 $user=New-LocalUser -Name NaryaLabRunner -Password $RunnerCredential.Password -Description 'Dedicated approved Narya lab jobs only' -ErrorAction Stop
 Add-LocalGroupMember -SID 'S-1-5-32-544' -Member $user
}
$runnerSid=$user.SID.Value
function Set-PackageDirectory([string]$Path,[string]$Owner,[string]$Writer,[string]$Reader) {
 if(Test-Path -LiteralPath $Path){if(-not $ResumePartialInstallation -or -not(Test-Path -LiteralPath $Path -PathType Container)){throw 'Existing directory requires reviewed partial-install reconciliation.'}}
 else{$null=New-Item -ItemType Directory -Path $Path -ErrorAction Stop}
 $acl=[Security.AccessControl.DirectorySecurity]::new();$acl.SetOwner([Security.Principal.SecurityIdentifier]::new($Owner));$acl.SetAccessRuleProtection($true,$false)
 foreach($sid in @('S-1-5-18','S-1-5-32-544',$Writer)|Where-Object {$_}|Select-Object -Unique){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),'FullControl','ContainerInherit,ObjectInherit','None','Allow'))}
 foreach($sid in @($runnerSid,$Reader)|Where-Object {$_}|Select-Object -Unique){if($sid -ne $Writer){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),'ReadAndExecute','ContainerInherit,ObjectInherit','None','Allow'))}}
 $scope=[VilyaLabRestorePrivilege]::EnableExisting()
 try{[IO.Directory]::SetAccessControl($Path,$acl)}finally{$scope.Dispose()}
 $actual=Get-Acl -LiteralPath $Path
 if($actual.GetOwner([Security.Principal.SecurityIdentifier]).Value -cne $Owner -or -not $actual.AreAccessRulesProtected){throw 'Directory owner/custody readback failed.'}
}
Set-PackageDirectory $root 'S-1-5-32-544' '' $callerSid
foreach($directory in @('engine','jobs')){Set-PackageDirectory (Join-Path $root $directory) 'S-1-5-32-544' '' ''}
foreach($m in $manifest.Files){
 $source=Join-Path $package $m.Path;$target=Join-Path $root $m.Path
 if((Get-FileHash $source).Hash -ine $m.SHA256){throw 'Package changed during installation; task not registered.'}
 $parent=Split-Path $target
 if(-not(Test-Path $parent)){
  $missing=@();$cursor=$parent
  while(-not(Test-Path -LiteralPath $cursor)){$missing=@($cursor)+$missing;$cursor=Split-Path $cursor}
  foreach($directory in $missing){Set-PackageDirectory $directory 'S-1-5-32-544' '' ''}
 }
 [IO.File]::Copy($source,$target,[bool]$ResumePartialInstallation)
 $acl=[Security.AccessControl.FileSecurity]::new();$acl.SetOwner([Security.Principal.SecurityIdentifier]::new('S-1-5-32-544'));$acl.SetAccessRuleProtection($true,$false)
 foreach($sid in @('S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),'FullControl','Allow'))}
 $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($runnerSid),'ReadAndExecute','Allow'));[IO.File]::SetAccessControl($target,$acl)
 if((Get-FileHash $target).Hash -ine $m.SHA256){throw 'Installed member readback failed.'}
}
Set-PackageDirectory (Join-Path $root 'work') $runnerSid $runnerSid ''
Set-PackageDirectory (Join-Path $root 'credentials') $runnerSid $runnerSid ''
Set-PackageDirectory (Join-Path $root 'inbox') 'S-1-5-32-544' $callerSid ''
# The runner can read requests but the caller cannot modify trusted code or jobs.
$engineFiles=@(Get-ChildItem (Join-Path $root 'engine') -File|ForEach-Object {@{Path=$_.Name;Length=[long]$_.Length;SHA256=(Get-FileHash $_.FullName).Hash}})
$jobs=@(foreach($id in $manifest.Jobs){@{JobId=$id;SHA256=(Get-FileHash (Join-Path $root "jobs\$id\job.json")).Hash}})
$c=@{Version=1;TaskName='NaryaLabRunner';RunnerAccount=$account;RunnerSid=$runnerSid;CallerSid=$callerSid;VmIds=@('38d3b5ee-bcf9-4b2c-a596-51844545ea74','fdfccd61-8e30-4416-859d-37956b58afa0');EngineFiles=$engineFiles;Jobs=$jobs}
$configurationPath=Join-Path $root 'configuration.json'
[IO.File]::WriteAllText($configurationPath,($c|ConvertTo-Json -Depth 12),[Text.UTF8Encoding]::new($false))
$configTemplate=Get-Acl (Join-Path $root 'engine\TestVm.LabAdmission.ps1')
# A Get-Acl object has no modified sections; applying it to another file can be a no-op.
$configAcl=[Security.AccessControl.FileSecurity]::new()
$sections=[Security.AccessControl.AccessControlSections]'Access,Owner,Group'
$configAcl.SetSecurityDescriptorSddlForm($configTemplate.GetSecurityDescriptorSddlForm($sections),$sections)
[IO.File]::SetAccessControl($configurationPath,$configAcl)
. (Join-Path $root 'engine\TestVm.LabAdmission.ps1')
$null=Assert-TestVmLabProtectedPath $configurationPath
$approvedConfigurationHash=(Get-FileHash $configurationPath).Hash
& (Join-Path $root 'engine\Provision-TestVmLabRunner.ps1') -ConfigurationPath $configurationPath -ApprovedConfigurationHash $approvedConfigurationHash -Install -RunnerCredential $RunnerCredential
Write-Output 'Installation complete but NOT STARTED. Enroll guest credentials as the dedicated identity before any job request.'
