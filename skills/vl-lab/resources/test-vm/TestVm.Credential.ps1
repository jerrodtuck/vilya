# Local Windows credential enrollment. No login is attempted by these functions.
function Get-TestVmCredentialFile {
    param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][string]$ExpectedUserName,[Parameter(Mandatory)][guid]$VmId)
    try {
        Add-Type -AssemblyName System.Security
        $file=Get-Item -LiteralPath $Path -ErrorAction Stop
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unsafe file.' }
        $bytes=[IO.File]::ReadAllBytes($file.FullName)
        $plain=[Security.Cryptography.ProtectedData]::Unprotect($bytes,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
        try { $bound=[Management.Automation.PSSerializer]::Deserialize([Text.Encoding]::UTF8.GetString($plain)) }
        finally { [Array]::Clear($plain,0,$plain.Length) }
        if ($bound.VmId -ne [string]$VmId) { throw 'VM binding mismatch.' }; $credential=$bound.Credential
        if ($credential -isnot [pscredential] -or $credential.UserName -ine $ExpectedUserName -or $credential.Password.Length -eq 0) { throw 'Unexpected credential.' }
        return $credential
    } catch { throw 'Stored guest credential is unavailable or mismatched. Run explicit approved Register-TestVmCredential setup under the runner Windows identity; no prompt or authentication was attempted.' }
}
function Save-TestVmCredentialFile {
    param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][pscredential]$Credential,[Parameter(Mandatory)][guid]$VmId)
    $full=[IO.Path]::GetFullPath($Path)
    $directory=Split-Path $full
    if (Test-Path -LiteralPath $full) { throw 'Credential file already exists; refusing overwrite.' }
    if ($Credential.Password.Length -eq 0) { throw 'Empty guest credential.' }
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    if ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unsafe credential directory.' }
    $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
    $acl=[Security.AccessControl.DirectorySecurity]::new()
    $acl.SetAccessRuleProtection($true,$false)
    $acl.SetOwner($sid)
    foreach ($identity in @($sid.Value,'S-1-5-18','S-1-5-32-544')) {
        $rule=[Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($identity),'FullControl','ContainerInherit,ObjectInherit','None','Allow')
        $acl.AddAccessRule($rule)
    }
    # Persist only the modified DACL/owner; Set-Acl can request unavailable SACL privileges.
    [IO.Directory]::SetAccessControl($directory,$acl)
    Add-Type -AssemblyName System.Security
    $plain=[Text.Encoding]::UTF8.GetBytes([Management.Automation.PSSerializer]::Serialize(@{VmId=[string]$VmId;Credential=$Credential}))
    try { $bytes=[Security.Cryptography.ProtectedData]::Protect($plain,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser) }
    finally { [Array]::Clear($plain,0,$plain.Length) }
    $stream=[IO.File]::Open($full,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
}
function Register-TestVmCredential {
    param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][string]$ExpectedUserName,[Parameter(Mandatory)][guid]$VmId)
    if (Test-Path -LiteralPath $Path) { return Get-TestVmCredentialFile $Path $ExpectedUserName $VmId }
    $credential=Get-Credential -UserName $ExpectedUserName -Message 'One-time guest Windows password enrollment (not PIN). Encrypted for this host Windows user; no password is printed.'
    if (-not $credential -or $credential.UserName -ine $ExpectedUserName -or $credential.Password.Length -eq 0) { throw 'Guest enrollment cancelled or account mismatch.' }
    Save-TestVmCredentialFile $Path $credential $VmId
    Get-TestVmCredentialFile $Path $ExpectedUserName $VmId
}
# Explicit initial pair setup only. Never called by the normal runner.
function Register-TestVmPairCredential {
 param([Parameter(Mandatory)][guid[]]$VmIds,[string]$Directory=(Join-Path $env:LOCALAPPDATA 'Vilya\Lab\credentials'))
 if($VmIds.Count -ne 2 -or $VmIds[0] -eq $VmIds[1] -or $VmIds -contains [guid]::Empty){throw 'Two distinct allocated VM IDs required.'}
 $paths=@($VmIds | ForEach-Object {Join-Path $Directory "$env:COMPUTERNAME-$_.bin"})
 foreach($path in $paths){if(Test-Path -LiteralPath $path){throw 'Existing pair enrollment requires explicit reconciliation; no overwrite.'}}
 $credential=Get-Credential -UserName 'lab-admin' -Message 'Approved one-time disposable Windows lab pair setup. Password stays local; normal runs never prompt.'
 if(-not $credential -or $credential.UserName -ine 'lab-admin' -or $credential.Password.Length -eq 0){throw 'Enrollment cancelled or account mismatch.'}
 for($i=0;$i -lt 2;$i++){Save-TestVmCredentialFile $paths[$i] $credential $VmIds[$i];$null=Get-TestVmCredentialFile $paths[$i] 'lab-admin' $VmIds[$i]}
}
