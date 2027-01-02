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

function Assert-TestVmAdministrator {
 $p=[Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
 if(-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Elevated Windows PowerShell host required.'}
}
