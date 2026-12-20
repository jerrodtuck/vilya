# Reviewable setup artifact. ValidateOnly is read-only and never prompts or enrolls.
[CmdletBinding(DefaultParameterSetName='Validate')]
param([Parameter(Mandatory)][string]$ConfigurationPath,[Parameter(Mandatory)][string]$ApprovedConfigurationHash,
 [Parameter(Mandatory,ParameterSetName='Validate')][switch]$ValidateOnly,
 [Parameter(Mandatory,ParameterSetName='Install')][switch]$Install,
 [Parameter(Mandatory,ParameterSetName='Install')][pscredential]$RunnerCredential)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.LabAdmission.ps1"
$c=Read-TestVmLabConfiguration $ConfigurationPath $ApprovedConfigurationHash
$root=Split-Path ([IO.Path]::GetFullPath($ConfigurationPath)) -Parent
$account=[Security.Principal.NTAccount]::new($c.RunnerAccount)
if($account.Translate([Security.Principal.SecurityIdentifier]).Value -cne $c.RunnerSid){throw 'Precreated dedicated Windows account does not match approved SID.'}
foreach($job in $c.Jobs){$null=Resolve-TestVmLabJob $c $root $job.JobId}
$native=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
if(-not(Test-Path -LiteralPath $native)){throw 'Native Windows PowerShell 5.1 executable absent.'}
$dispatcher=Join-Path $root 'engine\Invoke-TestVmLabDispatcher.ps1'
$arguments='-NoProfile -NonInteractive -File "'+$dispatcher+'"'
if($ValidateOnly){[pscustomobject]@{Disposition='ValidatedOnly';TaskName=$c.TaskName;Executable=$native;Arguments=$arguments;Triggers=0;Changed=$false;CredentialsRead=$false;VmActions=0;Remaining='Dedicated profile/DPAPI enrollment, administrator review and explicit installation remain.'};return}
$principal=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if(-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) -or [Security.Principal.WindowsIdentity]::GetCurrent().User.Value -ceq $c.RunnerSid){throw 'Separate authorized administrator installation required.'}
if($RunnerCredential.UserName -ine $c.RunnerAccount -or $RunnerCredential.Password.Length -eq 0){throw 'Explicit dedicated task password credential required.'}
if(Get-ScheduledTask -TaskName $c.TaskName -ErrorAction SilentlyContinue){throw 'Existing task is never replaced.'}
$pin=Join-Path $root 'configuration.sha256'
if(Test-Path -LiteralPath $pin){throw 'Existing configuration pin is never replaced.'}
# Independently supplied digest, not a self-approval computed from configuration contents.
[IO.File]::WriteAllText($pin,$ApprovedConfigurationHash,[Text.UTF8Encoding]::new($false))
$acl=[Security.AccessControl.FileSecurity]::new();$acl.SetOwner([Security.Principal.SecurityIdentifier]::new('S-1-5-32-544'));$acl.SetAccessRuleProtection($true,$false)
foreach($sid in @('S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),'FullControl','Allow'))}
$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($c.RunnerSid),'ReadAndExecute','Allow'));[IO.File]::SetAccessControl($pin,$acl)
$null=Assert-TestVmLabProtectedPath $pin
$action=New-ScheduledTaskAction -Execute $native -Argument $arguments -WorkingDirectory (Join-Path $root 'engine')
$settings=New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 1) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
$taskPrincipal=New-ScheduledTaskPrincipal -UserId $c.RunnerAccount -LogonType Password -RunLevel Highest
$definition=New-ScheduledTask -Action $action -Settings $settings -Principal $taskPrincipal
# Scheduler requires the password at its native registration boundary. Never persist/emit it here.
$plain=$RunnerCredential.GetNetworkCredential().Password
try{$null=Register-ScheduledTask -TaskName $c.TaskName -InputObject $definition -User $c.RunnerAccount -Password $plain -ErrorAction Stop}finally{$plain=$null}
$service=New-Object -ComObject 'Schedule.Service';$service.Connect();$registered=$service.GetFolder('\').GetTask($c.TaskName)
$taskSddl='D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GRGX;;;'+$c.RunnerSid+')(A;;GRGX;;;'+$c.CallerSid+')'
$registered.SetSecurityDescriptor($taskSddl,0)
$actual=$service.GetFolder('\').GetTask($c.TaskName)
Assert-TestVmLabTaskDefinition $actual.Definition $native $arguments (Join-Path $root 'engine') $c.RunnerAccount
$expectedAcl=[Security.AccessControl.RawSecurityDescriptor]::new($taskSddl)
$actualAcl=[Security.AccessControl.RawSecurityDescriptor]::new($actual.GetSecurityDescriptor(4))
if($expectedAcl.GetSddlForm([Security.AccessControl.AccessControlSections]::Access) -cne $actualAcl.GetSddlForm([Security.AccessControl.AccessControlSections]::Access)){throw 'Installed task access differs; do not submit a job.'}
[pscustomobject]@{Disposition='InstalledNotStarted';TaskName=$c.TaskName;Changed=$true;CredentialsEnrolled=$false;VmActions=0;Required='Verify task ACL and dedicated-profile DPAPI enrollment before any independently permitted job submission.'}
