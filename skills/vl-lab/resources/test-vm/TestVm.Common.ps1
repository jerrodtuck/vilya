Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-TestVmNameAllowed {
    param(
        [Parameter(Mandatory)]
        [string]$VmName,

        [Parameter(Mandatory)]
        [string]$NamePrefix
    )

    if ([string]::IsNullOrWhiteSpace($VmName)) {
        throw 'VmName cannot be empty.'
    }
    if ([string]::IsNullOrWhiteSpace($NamePrefix)) {
        throw 'NamePrefix cannot be empty.'
    }
    if ($VmName -match '[*?\[\]/\\]' -or $NamePrefix -match '[*?\[\]/\\]') {
        throw 'VM identity and prefix must be literal names without path separators.'
    }
    if (-not $VmName.StartsWith($NamePrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw @"
Refusing to operate on VM '$VmName'.
Allowed name prefix: '$NamePrefix' (protects unrelated guests).
Pass -VmName that starts with the prefix, or override -NamePrefix only if you intend a different harness naming scheme.
"@
    }
}

# The lab settings of this computer and Windows identity, next to the credentials (#500). An update of the skills does not touch it.
function Get-TestVmLabSettingsPath { Join-Path $env:LOCALAPPDATA 'Vilya\Lab\lab-slots.json' }

# The facts of the caller's token. Tests replace this function.
# IsInRole is true only for an enabled group, so a deny-only entry is false. A token that is not elevated
# holds its Administrators group as deny-only: that claim marks an Administrator who can elevate.
function Get-TestVmHostToken {
 $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
 $principal=[Security.Principal.WindowsPrincipal]::new($identity)
 [pscustomobject]@{
  HyperVAdministrator=$principal.IsInRole([Security.Principal.SecurityIdentifier]::new('S-1-5-32-578'))
  ElevatedAdministrator=$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  DenyOnlyAdministrator=[bool]@($identity.Claims|Where-Object {$_.Type -like '*/denyonlysid' -and $_.Value -eq 'S-1-5-32-544'}).Count
 }
}

# The one host right of the engine (#414).
function Test-TestVmHostRight {
 $token=Get-TestVmHostToken
 $token.HyperVAdministrator -or $token.ElevatedAdministrator
}
function Assert-TestVmHostRight {
 if(-not (Test-TestVmHostRight)){throw 'The caller must be a member of the Hyper-V Administrators group. Elevation is not necessary.'}
}
