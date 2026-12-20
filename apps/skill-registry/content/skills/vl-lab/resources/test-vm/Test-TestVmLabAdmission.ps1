# Host-only admission checks. No provisioning or installed-state changes.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot\TestVm.LabAdmission.ps1"
. "$PSScriptRoot\TestVm.Credential.ps1"

$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ('vilya-lab-admission-' + [guid]::NewGuid().ToString('N'))
$null = [IO.Directory]::CreateDirectory($fixtureRoot)
$passed = 0
function Assert-Fixture([bool]$Condition, [string]$Name) {
    if (-not $Condition) { throw "FAIL: $Name" }
    Write-Output "PASS: $Name"
    $script:passed++
}
function Assert-Rejected([scriptblock]$Action, [string]$Name) {
    $rejected = $false
    try { & $Action | Out-Null } catch { $rejected = $true }
    Assert-Fixture $rejected $Name
}
try {
    Assert-TestVmLabRelative 'payload/scenario.ps1'
    Assert-Fixture $true 'relative member accepted'
    Assert-Rejected { Assert-TestVmLabRelative '../outside.ps1' } 'parent traversal rejected'
    Assert-Rejected { Assert-TestVmLabRelative 'C:\outside.ps1' } 'absolute path rejected'

    $requestPath = Join-Path $fixtureRoot 'request.json'
    [IO.File]::WriteAllText($requestPath, '{"JobId":"approved-job"}')
    Assert-Fixture ((Read-TestVmLabRequest $requestPath) -ceq 'approved-job') 'literal job ID accepted'
    [IO.File]::WriteAllText($requestPath, '{"JobId":"approved-job","Command":"anything"}')
    Assert-Rejected { Read-TestVmLabRequest $requestPath } 'extra command field rejected'
    [IO.File]::WriteAllText($requestPath, '{"JobId":"../outside"}')
    Assert-Rejected { Read-TestVmLabRequest $requestPath } 'path-shaped job ID rejected'

    # These security descriptors remain in memory; no ACL is installed.
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetOwner((New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'))
    $acl.SetAccessRuleProtection($true, $false)
    Assert-TestVmLabAcl $acl $true
    Assert-Fixture $true 'synthetic protected administrator custody accepted'
    $everyoneSid = [Security.Principal.SecurityIdentifier]::new('S-1-1-0')
    $rule = [Security.AccessControl.FileSystemAccessRule]::new($everyoneSid, 'Write', 'Allow')
    $acl.AddAccessRule($rule)
    Assert-Rejected { Assert-TestVmLabAcl $acl $true } 'synthetic untrusted writer rejected'

    $terminal = [pscustomobject]@{Success=$true;JobClosed=$true;ZeroDescendants=$true;Canonical=[pscustomobject]@{CanonicalReturnSucceeded=$true;VerificationDisposition='Verified'}}
    Assert-TestVmLabTerminal $terminal
    Assert-Fixture $true 'actual controller terminal schema accepted'
    $terminal.JobClosed=$false
    Assert-Rejected { Assert-TestVmLabTerminal $terminal } 'unclosed job cannot report completion'
    $terminal.JobClosed=$true
    $terminal.Canonical.VerificationDisposition='VerificationDiscrepancy'
    Assert-Rejected { Assert-TestVmLabTerminal $terminal } 'unverified canonical return rejected'

    # In-memory Task Scheduler-shaped objects; never create a COM scheduler.
    $action=[pscustomobject]@{Path='C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe';Arguments='-NoProfile -NonInteractive -File "C:\fixed\dispatcher.ps1"';WorkingDirectory='C:\fixed'}
    $actions=[pscustomobject]@{Count=1;First=$action}
    $actions|Add-Member -MemberType ScriptMethod -Name Item -Value {param($index) if($index -ne 1){throw 'Invalid action index'}; $this.First}
    $fixtureAccount=[Security.Principal.WindowsIdentity]::GetCurrent().Name
    $fixtureSid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $definition=[pscustomobject]@{Triggers=[pscustomobject]@{Count=0};Actions=$actions;Principal=[pscustomobject]@{UserId=$fixtureAccount;LogonType=1;RunLevel=1};Settings=[pscustomobject]@{ExecutionTimeLimit='PT1H';MultipleInstances=2}}
    Assert-TestVmLabTaskDefinition $definition $action.Path $action.Arguments 'C:\fixed' $fixtureAccount
    Assert-Fixture $true 'fixed finite password task definition accepted'
    $definition.Principal.LogonType=2
    Assert-Rejected { Assert-TestVmLabTaskDefinition $definition $action.Path $action.Arguments 'C:\fixed' $fixtureAccount } 'S4U cannot silently replace password logon'
    $definition.Principal.LogonType=1
    $definition.Principal.UserId='S-1-5-18'
    Assert-Rejected { Assert-TestVmLabTaskDefinition $definition $action.Path $action.Arguments 'C:\fixed' $fixtureAccount } 'different runner identity rejected'
    $definition.Principal.UserId=$fixtureSid
    Assert-TestVmLabTaskDefinition $definition $action.Path $action.Arguments 'C:\fixed' $fixtureAccount
    Assert-Fixture $true 'scheduler SID representation resolves to the exact approved account'
    $definition.Principal.UserId=($fixtureAccount -split '\\')[-1]
    Assert-TestVmLabTaskDefinition $definition $action.Path $action.Arguments 'C:\fixed' $fixtureAccount
    Assert-Fixture $true 'scheduler local account representation resolves to the exact approved account'
    $definition.Principal.UserId=$fixtureAccount
    $definition.Settings.ExecutionTimeLimit='PT0S'
    Assert-Rejected { Assert-TestVmLabTaskDefinition $definition $action.Path $action.Arguments 'C:\fixed' $fixtureAccount } 'unlimited task lifetime rejected'
    $definition.Settings.ExecutionTimeLimit='PT1H'
    $definition.Actions.First.Arguments='-Command anything'
    Assert-Rejected { Assert-TestVmLabTaskDefinition $definition $action.Path '-NoProfile -NonInteractive -File "C:\fixed\dispatcher.ps1"' 'C:\fixed' $fixtureAccount } 'arbitrary task command rejected'

    # Native scheduler definition object only. Never register or start a task.
    $scheduler=New-Object -ComObject 'Schedule.Service'
    $scheduler.Connect()
    $nativeDefinition=$scheduler.NewTask(0)
    $nativeDefinition.Principal.UserId=[Security.Principal.WindowsIdentity]::GetCurrent().Name
    $nativeDefinition.Principal.LogonType=1
    $nativeDefinition.Principal.RunLevel=1
    $nativeDefinition.Settings.ExecutionTimeLimit='PT1H'
    $nativeDefinition.Settings.MultipleInstances=2
    $nativeAction=$nativeDefinition.Actions.Create(0)
    $nativeAction.Path=$action.Path
    $nativeAction.Arguments='-NoProfile -NonInteractive -File "C:\fixed\dispatcher.ps1"'
    $nativeAction.WorkingDirectory='C:\fixed'
    Assert-TestVmLabTaskDefinition $nativeDefinition $nativeAction.Path $nativeAction.Arguments 'C:\fixed' ([Security.Principal.WindowsIdentity]::GetCurrent().Name)
    Assert-Fixture $true 'native unregistered scheduler definition matches fixed task contract'
    $testRunner='S-1-5-21-1-2-3-1001';$testCaller='S-1-5-21-1-2-3-1002'
    $taskAcl="D:(A;;FA;;;SY)(A;;FA;;;BA)(A;;0x1200a9;;;$testRunner)(A;;0x1200a9;;;$testCaller)(A;;FR;;;$testRunner)"
    Assert-TestVmLabTaskAcl $taskAcl $testRunner $testCaller
    Assert-Fixture $true 'scheduler-expanded rights and redundant runner-read ACE preserve exact access'
    Assert-TestVmLabTaskAcl "D:P(A;;GA;;;SY)(A;;GA;;;BA)(A;;GRGX;;;$testRunner)(A;;GRGX;;;$testCaller)" $testRunner $testCaller
    Assert-Fixture $true 'requested generic task rights map to the same exact access'
    Assert-Rejected {Assert-TestVmLabTaskAcl ($taskAcl+'(A;;FR;;;WD)') $testRunner $testCaller} 'unexpected task reader rejected'
    Assert-Rejected {Assert-TestVmLabTaskAcl ($taskAcl+"(A;;FW;;;$testCaller)") $testRunner $testCaller} 'additional caller task write access rejected'

    # Compile and query token metadata only; never enable a privilege in this fixture.
    if(-not ('VilyaLabRestorePrivilege' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TestVm.LabSetup.Native.cs')}
    $hasRestore=[VilyaLabRestorePrivilege]::HasRestorePrivilege()
    Assert-Fixture ($hasRestore -is [bool]) 'setup privilege availability query is native and read-only'
    $nativePrivilegeType=[VilyaLabRestorePrivilege].GetNestedType('Privilege',[Reflection.BindingFlags]::NonPublic)
    Assert-Fixture ([Runtime.InteropServices.Marshal]::SizeOf([Activator]::CreateInstance($nativePrivilegeType)) -eq 16) 'native single-privilege layout is 16 bytes'

    # A synthetic, nonexistent guest identity, used only for local DPAPI round-trip.
    # No account is created and no authentication is attempted.
    $credentialDirectory=Join-Path $fixtureRoot 'synthetic-credentials'
    $credentialPath=Join-Path $credentialDirectory 'fixture.bin'
    $syntheticPassword=ConvertTo-SecureString ([guid]::NewGuid().ToString('N')) -AsPlainText -Force
    $syntheticCredential=[pscredential]::new('fixture-only-not-a-real-account',$syntheticPassword)
    $fixtureVm=[guid]::NewGuid()
    Save-TestVmCredentialFile -Path $credentialPath -Credential $syntheticCredential -VmId $fixtureVm
    $roundTrip=Get-TestVmCredentialFile -Path $credentialPath -ExpectedUserName 'fixture-only-not-a-real-account' -VmId $fixtureVm
    Assert-Fixture ($roundTrip.UserName -ceq $syntheticCredential.UserName) 'local synthetic DPAPI binding round-trip without guest authentication'
    Assert-Rejected { Get-TestVmCredentialFile -Path $credentialPath -ExpectedUserName 'fixture-only-not-a-real-account' -VmId ([guid]::NewGuid()) } 'wrong VM cannot use a local credential binding'
    $aclTemplate=Get-Acl -LiteralPath $credentialPath
    $aclTemplate.SetAccessRuleProtection($true,$true)
    [IO.File]::SetAccessControl($credentialPath,$aclTemplate)
    $aclTemplate=Get-Acl -LiteralPath $credentialPath
    $aclCopy=[Security.AccessControl.FileSecurity]::new()
    $aclSections=[Security.AccessControl.AccessControlSections]'Access,Owner,Group'
    $aclCopy.SetSecurityDescriptorSddlForm($aclTemplate.GetSecurityDescriptorSddlForm($aclSections),$aclSections)
    $aclTarget=Join-Path $fixtureRoot 'request.json'
    [IO.File]::SetAccessControl($aclTarget,$aclCopy)
    $copiedAcl=Get-Acl -LiteralPath $aclTarget
    Assert-Fixture ($copiedAcl.AreAccessRulesProtected -and $copiedAcl.GetSecurityDescriptorSddlForm([Security.AccessControl.AccessControlSections]::All) -ceq $aclTemplate.GetSecurityDescriptorSddlForm([Security.AccessControl.AccessControlSections]::All)) 'fresh security descriptor transfers actual owner and protected DACL to another file'
    $roundTrip=$null;$syntheticCredential=$null;$syntheticPassword=$null

    foreach ($name in @('Provision-TestVmLabRunner.ps1','Invoke-TestVmLabDispatcher.ps1','TestVm.LabAdmission.ps1','New-TestVmLabRunnerPackage.ps1','Install-TestVmLabRunnerPackage.ps1','Register-TestVmLabRunnerGuestCredential.ps1')) {
        $tokens=$null; $parseErrors=$null
        $null=[Management.Automation.Language.Parser]::ParseFile((Join-Path $PSScriptRoot $name),[ref]$tokens,[ref]$parseErrors)
        Assert-Fixture ($parseErrors.Count -eq 0) "$name parses in native PowerShell"
    }

    $packagePath=Join-Path $fixtureRoot 'package'
    $packageResult=& "$PSScriptRoot\New-TestVmLabRunnerPackage.ps1" -Destination $packagePath
    Assert-Fixture ($packageResult.Disposition -eq 'PackagedNotInstalled' -and $packageResult.Jobs -eq 1) 'complete host-readiness package built without installation'
    $validation=& "$PSScriptRoot\Install-TestVmLabRunnerPackage.ps1" -PackagePath $packagePath -ApprovedPackageHash $packageResult.ApprovedPackageHash -CallerAccount ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -ValidateOnly
    Assert-Fixture ($validation.Disposition -eq 'PackageValidatedNotInstalled' -and -not $validation.Changed -and $validation.VmActions -eq 0) 'one-time setup validates without provisioning or credential prompts'
    Assert-Rejected { & "$PSScriptRoot\Install-TestVmLabRunnerPackage.ps1" -PackagePath $packagePath -ApprovedPackageHash ('0'*64) -CallerAccount ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -ValidateOnly } 'incorrect independently approved bundle digest rejected'
    [IO.File]::AppendAllText((Join-Path $packagePath 'engine\Invoke-TestVmLabDispatcher.ps1'),"`n# fixture tamper")
    Assert-Rejected { & "$PSScriptRoot\Install-TestVmLabRunnerPackage.ps1" -PackagePath $packagePath -ApprovedPackageHash $packageResult.ApprovedPackageHash -CallerAccount ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -ValidateOnly } 'changed packaged privileged entry rejected before setup'

    Write-Output "Admission fixture passed: $passed checks. No runner or provisioning invoked."
} finally {
    $ownedPackage=Join-Path $fixtureRoot 'package'
    if([IO.Directory]::Exists($ownedPackage)){
        if(-not [IO.Path]::GetFullPath($ownedPackage).StartsWith([IO.Path]::GetFullPath($fixtureRoot).TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Fixture cleanup containment failed.'}
        [IO.Directory]::Delete($ownedPackage,$true)
    }
    # Delete only the two fixture-owned paths; no recursive cleanup.
    if ([IO.File]::Exists((Join-Path $fixtureRoot 'request.json'))) {
        [IO.File]::Delete((Join-Path $fixtureRoot 'request.json'))
    }
    $syntheticFile=Join-Path $fixtureRoot 'synthetic-credentials\fixture.bin'
    if([IO.File]::Exists($syntheticFile)){[IO.File]::Delete($syntheticFile)}
    $syntheticDirectory=Join-Path $fixtureRoot 'synthetic-credentials'
    if([IO.Directory]::Exists($syntheticDirectory)){[IO.Directory]::Delete($syntheticDirectory,$false)}
    [IO.Directory]::Delete($fixtureRoot, $false)
}
