# Narrow repair for the independently observed v3 configuration ACL failure.
[CmdletBinding()]
param([Parameter(Mandatory)][switch]$Repair)
$ErrorActionPreference='Stop'
if($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1){throw 'Use Windows PowerShell 5.1.'}
if(-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Run in the existing Administrator Windows PowerShell window.'}
$root='C:\ProgramData\NaryaLabRunner'
$package='C:\Users\jerro\.codex\artifacts\narya-lab-runner-setup-v3'
$manifestPath=Join-Path $package 'package.json'
if((Get-FileHash -LiteralPath $manifestPath).Hash -cne '0620E0AC9D4A86CA078D64E7FB29CAB4869F24ED6A1AF6B2D54BEF0FD06AB3B0'){throw 'Frozen v3 package differs.'}
$manifest=Get-Content -LiteralPath $manifestPath -Raw|ConvertFrom-Json
if($manifest.Version -ne 1 -or @($manifest.Files).Count -ne 44){throw 'Unexpected package shape.'}
if(Get-ScheduledTask -TaskName NaryaLabRunner -ErrorAction SilentlyContinue){throw 'Task already exists; this repair must not replace it.'}
$pin=Join-Path $root 'configuration.sha256'
if(Test-Path -LiteralPath $pin){throw 'Configuration pin already exists; stop for reconciliation.'}
if(@(Get-ChildItem -LiteralPath $root -Recurse -Force|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Installed tree contains a reparse point.'}
foreach($member in $manifest.Files){
 if([IO.Path]::IsPathRooted($member.Path) -or $member.Path -match '[:\x00-\x1f]|(^|[\\/])\.\.([\\/]|$)'){throw 'Unexpected package member.'}
 $installed=Join-Path $root $member.Path
 if((Get-Item -LiteralPath $installed).Length -ne $member.Length -or (Get-FileHash -LiteralPath $installed).Hash -ine $member.SHA256){throw 'Installed v3 bytes differ; no repair performed.'}
}
$configuration=Join-Path $root 'configuration.json'
$expectedConfigurationHash='410E20A85FBA32EF4AA48CE7212359E0BB70D2328DB47B2A0A2AA9850607F327'
if((Get-FileHash -LiteralPath $configuration).Hash -cne $expectedConfigurationHash){throw 'Configuration differs from the observed failed installation.'}
$c=Get-Content -LiteralPath $configuration -Raw|ConvertFrom-Json
if($c.RunnerSid -cne 'S-1-5-21-715546998-4039569546-3317277171-1013' -or $c.CallerSid -cne 'S-1-5-21-715546998-4039569546-3317277171-1001' -or $c.RunnerAccount -cne 'JERROD-WIN-DEV\NaryaLabRunner'){throw 'Observed dedicated identity binding differs.'}
. (Join-Path $root 'engine\TestVm.LabAdmission.ps1')
$null=Assert-TestVmLabProtectedPath $root -Directory
$templatePath=Join-Path $root 'engine\TestVm.LabAdmission.ps1'
$null=Assert-TestVmLabProtectedPath $templatePath
$oldAcl=Get-Acl -LiteralPath $configuration
if($oldAcl.GetOwner([Security.Principal.SecurityIdentifier]).Value -cne 'S-1-5-32-544'){throw 'Configuration owner differs.'}
# Check existing ACL for untrusted writers without requiring the missing protection bit.
$null=Assert-TestVmLabAcl $oldAcl $false
$runner=Get-Credential -UserName 'JERROD-WIN-DEV\NaryaLabRunner' -Message 'Enter the EXISTING dedicated runner password. No account or password will be changed.'
try {
 if($runner.UserName -ine $c.RunnerAccount -or $runner.Password.Length -eq 0){throw 'Existing dedicated runner credential required.'}
 $sections=[Security.AccessControl.AccessControlSections]'Access,Owner,Group'
 $template=Get-Acl -LiteralPath $templatePath
 $acl=[Security.AccessControl.FileSecurity]::new()
 $acl.SetSecurityDescriptorSddlForm($template.GetSecurityDescriptorSddlForm($sections),$sections)
 [IO.File]::SetAccessControl($configuration,$acl)
 $null=Assert-TestVmLabProtectedPath $configuration
 if((Get-FileHash -LiteralPath $configuration).Hash -cne $expectedConfigurationHash){throw 'Configuration content changed; task not registered.'}
 # Full configuration, engine, approved job and custody validation before registration.
 & (Join-Path $root 'engine\Provision-TestVmLabRunner.ps1') -ConfigurationPath $configuration -ApprovedConfigurationHash $expectedConfigurationHash -ValidateOnly
 & (Join-Path $root 'engine\Provision-TestVmLabRunner.ps1') -ConfigurationPath $configuration -ApprovedConfigurationHash $expectedConfigurationHash -Install -RunnerCredential $runner
} finally {$runner=$null}

