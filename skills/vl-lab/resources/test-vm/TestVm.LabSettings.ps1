# The lab settings of one computer and the state record of the slot check (#500).
# The settings file is not in the repository. Only the slot check writes the state record.
Set-StrictMode -Version Latest
. "$PSScriptRoot\TestVm.Common.ps1"
. "$PSScriptRoot\TestVm.FreeSpace.ps1"

function ConvertTo-TestVmSha256([byte[]]$Bytes) {
 $hash=[Security.Cryptography.SHA256]::Create()
 try{([BitConverter]::ToString($hash.ComputeHash($Bytes))).Replace('-','')}finally{$hash.Dispose()}
}

function Assert-TestVmLabKeys($Value,[string[]]$Keys,[string]$Where) {
 if($Value -isnot [pscustomobject]){throw "$Where is not a JSON object."}
 foreach($key in $Keys){if(-not $Value.PSObject.Properties[$key]){throw "$Where has no key '$key'."}}
}

# Each required key, each ID and each name. A refusal names the key or the slot, and the path.
function Assert-TestVmLabShape($Data,[string]$Path) {
 $name='^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$';$at="Lab settings $Path"
 Assert-TestVmLabKeys $Data @('version','host_id','guest_user','slots') $at
 if($Data.version -ne 1){throw "${at}: unsupported value of key 'version'."}
 foreach($key in @('host_id','guest_user')){if([string]$Data.$key -notmatch $name){throw "${at}: invalid value of key '$key'."}}
 $entries=@($Data.slots);$slots=@{};$ids=@{};$networked=0
 if(-not $entries.Count){throw "${at}: key 'slots' holds no slot."}
 for($i=0;$i -lt $entries.Count;$i++){
  $s=$entries[$i]
  Assert-TestVmLabKeys $s @('slot','vm_id','vm_name','baseline_checkpoint_id','baseline_checkpoint_name','guest_computer_name') "${at}: entry $($i+1)"
  if([string]$s.slot -notmatch '^[0-9]{2}$'){throw "${at}: entry $($i+1), key 'slot' is not a two-digit number."}
  $here="${at}: slot $($s.slot)"
  if($slots.ContainsKey([string]$s.slot)){throw "$here is in the file two times."}
  foreach($key in @('vm_id','baseline_checkpoint_id')){$id=[guid]::Empty;if(-not [guid]::TryParse([string]$s.$key,[ref]$id) -or $id -eq [guid]::Empty){throw "$here, key '$key' is not a GUID."}}
  foreach($key in @('vm_name','baseline_checkpoint_name')){if([string]$s.$key -notmatch $name){throw "$here, key '$key' is not a valid name."}}
  if($null -ne $s.guest_computer_name -and [string]$s.guest_computer_name -notmatch $name){throw "$here, key 'guest_computer_name' is not a valid name."}
  if($ids.ContainsKey([string][guid]$s.vm_id)){throw "$here, key 'vm_id' names the VM of a different slot."}
  # Optional (#436). A slot without the key has no network.
  if($s.PSObject.Properties['network']){
   $n=$s.network
   if($n -isnot [pscustomobject] -or @($n.PSObject.Properties).Count -ne 1 -or -not $n.PSObject.Properties['switch_name'] -or $n.switch_name -isnot [string] -or -not $n.switch_name.Trim() -or $n.switch_name -match '[\x00-\x1f]'){throw "$here, key 'network' is not an object with one text value, 'switch_name'."}
   $networked++
  }
  $slots[[string]$s.slot]=$true;$ids[[string][guid]$s.vm_id]=$true
 }
 if($Data.PSObject.Properties['internet_probe_targets']){
  $targets=$Data.internet_probe_targets;$octet='(25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])'
  $bad=$targets -isnot [array] -or -not @($targets).Count -or @($targets|Where-Object {$_ -isnot [string] -or $_ -notmatch "^($octet\.){3}${octet}:[1-9][0-9]{0,4}$" -or [int]($_ -split ':')[1] -gt 65535}).Count
  if($bad){throw "${at}: key 'internet_probe_targets' is not a list of 'IPv4 address:port' values."}
  # A target that no route to the internet reaches would pass the probe on a lab with internet access.
  $local=@($targets|Where-Object {$_ -match '^(0|10|127|169\.254|192\.168|172\.(1[6-9]|2[0-9]|3[01])|22[4-9]|2[3-5][0-9])\.'}).Count
  if($local){throw "${at}: key 'internet_probe_targets' holds a private, loopback, link-local or multicast address."}
 }elseif($networked){throw "${at}: a slot has the key 'network', so the file needs the key 'internet_probe_targets'."}
}

# The values of lab-slots.example.json: the host name, or an ID of the example form.
function Test-TestVmLabExampleValues($Data) {
 if([string]$Data.host_id -ieq 'EXAMPLE-HOST'){return $true}
 foreach($s in @($Data.slots)){
  foreach($id in @($s.vm_id,$s.baseline_checkpoint_id)){if([string]$id -match '^00000000-0000-4000-8000-0000000000[0-9]{2}$'){return $true}}
 }
 $false
}

# Reads and validates the file one time. The hash is the hash of the bytes that were validated.
# -AnyHost is for the read-only slot check, which skips the file of a different computer.
function Read-TestVmLabSettings {
 param([string]$Path=(Get-TestVmLabSettingsPath),[switch]$AnyHost)
 if(-not (Test-Path -LiteralPath $Path -PathType Leaf)){throw "No lab settings file at $Path. Copy lab-slots.example.json there and enter the values of your lab; see the guide (README.md, section 'Settings of your lab')."}
 $full=(Get-Item -LiteralPath $Path -Force).FullName
 $bytes=[IO.File]::ReadAllBytes($full)
 try{$data=[Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json}catch{throw "Lab settings $full are not valid JSON."}
 Assert-TestVmLabShape $data $full
 $null=Get-TestVmFreeSpaceMinimum Reserve $full;$null=Get-TestVmFreeSpaceMinimum Return $full
 if(Test-TestVmLabExampleValues $data){throw "These are the example values ($full). Enter the values of your lab; see the guide."}
 if(-not $AnyHost -and [string]$data.host_id -cne $env:COMPUTERNAME){throw "lab-slots.json names host $($data.host_id); this host is $env:COMPUTERNAME ($full)."}
 [pscustomobject]@{Data=$data;Sha256=(ConvertTo-TestVmSha256 $bytes);Path=$full}
}

function Get-TestVmLabCheckPath([string]$SettingsPath) {
 Join-Path (Split-Path -Parent $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($SettingsPath)) 'lab-slots.checked.json'
}

function Write-TestVmLabCheckRecord([string]$SettingsPath,[string]$Sha256) {
 [ordered]@{schema=1;settings_sha256=$Sha256;host_id=$env:COMPUTERNAME;checked_utc=[datetime]::UtcNow.ToString('o')}|
  ConvertTo-Json|Set-Content -LiteralPath (Get-TestVmLabCheckPath $SettingsPath) -Encoding UTF8
}

# True only when the record names this hash and this computer. An absent or unreadable record is false.
function Test-TestVmLabSettingsChecked([string]$SettingsPath,[string]$Sha256) {
 try{
  $record=Get-Content -LiteralPath (Get-TestVmLabCheckPath $SettingsPath) -Raw -ErrorAction Stop|ConvertFrom-Json
  [string]$record.settings_sha256 -ieq $Sha256 -and [string]$record.host_id -ceq $env:COMPUTERNAME
 }catch{$false}
}

# The gate of each entry that starts new work or resets a slot. It writes nothing.
function Assert-TestVmLabSettingsChecked([string]$SettingsPath=(Get-TestVmLabSettingsPath)) {
 $settings=Read-TestVmLabSettings $SettingsPath
 if(-not (Test-TestVmLabSettingsChecked $settings.Path $settings.Sha256)){
  throw "Lab settings $($settings.Path) are not the file that last passed the slot check on this computer. Run the read-only slot check, Test-TestVmLabSlots.ps1, then call this entry again. This call changed no VM and no lease."
 }
 $settings
}

# For evidence. It never refuses: a return must not stop here.
function Get-TestVmLabSettingsEvidence([string]$SettingsPath=(Get-TestVmLabSettingsPath)) {
 $sha=$null
 try{if(Test-Path -LiteralPath $SettingsPath -PathType Leaf){$sha=ConvertTo-TestVmSha256 ([IO.File]::ReadAllBytes((Get-Item -LiteralPath $SettingsPath -Force).FullName))}}catch{$sha=$null}
 $checked=[bool]($sha -and (Test-TestVmLabSettingsChecked $SettingsPath $sha))
 $note=if($checked){'The lab settings file is the file that passed the slot check.'}elseif($sha){'The lab settings file is not the file that passed the slot check.'}else{'No lab settings file was read.'}
 [ordered]@{settings_sha256=$sha;checked=$checked;note=$note;observed_utc=[datetime]::UtcNow.ToString('o')}
}

# Writes the evidence into the artifacts folder of a return, but never into a frozen export.
function Write-TestVmLabSettingsEvidence($Evidence,[string]$ArtifactsPath,[string]$FrozenRoot) {
 try{
  if(-not $ArtifactsPath -or -not (Test-Path -LiteralPath $ArtifactsPath -PathType Container)){return}
  if($FrozenRoot -and ([IO.Path]::GetFullPath($ArtifactsPath).TrimEnd('\')+'\').StartsWith([IO.Path]::GetFullPath($FrozenRoot).TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){return}
  $name='lab-settings-return-'+[datetime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')+'.json'
  $Evidence|ConvertTo-Json|Set-Content -LiteralPath (Join-Path $ArtifactsPath $name) -Encoding UTF8
 }catch{Write-Warning 'The lab settings evidence file was not written; the lease holds the values.'}
}
