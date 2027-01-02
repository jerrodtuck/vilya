# Shared by the fake-boundary suites (#500). It is not a suite and not an engine file.
# Each suite gets a temporary LOCALAPPDATA, so none reads or writes the lab settings of this computer.
function Use-TestVmFixtureAppData([string]$Root){$env:LOCALAPPDATA=Join-Path $Root 'appdata'}

# A settings file with fixture values for this computer. Without -Unchecked it also has the record of a passed slot check.
function Write-TestVmFixtureSettings {
 param([guid]$VmId=[guid]::NewGuid(),[guid]$BaselineId=[guid]::NewGuid(),[string]$Path=(Get-TestVmLabSettingsPath),[switch]$Unchecked)
 New-Item -ItemType Directory -Path (Split-Path -Parent $Path) -Force|Out-Null
 [ordered]@{version=1;host_id=$env:COMPUTERNAME;guest_user='lab-admin';slots=@([ordered]@{slot='01';vm_id=[string]$VmId;vm_name='narya-lab-fixture';baseline_checkpoint_id=[string]$BaselineId;baseline_checkpoint_name='fixture-baseline';guest_computer_name=$null})}|
  ConvertTo-Json -Depth 5|Set-Content -LiteralPath $Path -Encoding UTF8
 if(-not $Unchecked){Write-TestVmLabCheckRecord $Path (Read-TestVmLabSettings $Path).Sha256}
}
