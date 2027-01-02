# Free-space gate for Reserve and each checked return (#424). It reads only; it changes no VM, lease or file.
# A run checkpoint and a full run each need space, so a cycle must not start on a nearly full volume.
Set-StrictMode -Version Latest
. "$PSScriptRoot\TestVm.Common.ps1"

# Minimums in GB (1 GB = 2^30 bytes). The lab settings can set higher values under free_space_minimum_gb.
# The values here are also the lowest permitted values (#500).
function Get-TestVmFreeSpaceMinimum {
 param([Parameter(Mandatory)][ValidateSet('Reserve','Return')][string]$Stage,[string]$SlotsPath=(Get-TestVmLabSettingsPath))
 $defaults=@{Reserve=40;Return=10}
 $default=[pscustomobject]@{Stage=$Stage;MinimumGB=[double]$defaults[$Stage];Source='CodeDefault'}
 if(-not (Test-Path -LiteralPath $SlotsPath -PathType Leaf)){return $default}
 $data=Get-Content -LiteralPath $SlotsPath -Raw -ErrorAction Stop|ConvertFrom-Json
 $block=$data.PSObject.Properties['free_space_minimum_gb']
 if(-not $block){return $default}
 if($block.Value -isnot [pscustomobject]){throw "Invalid free_space_minimum_gb in lab-slots.json ($SlotsPath); the call is refused."}
 foreach($name in @($block.Value.PSObject.Properties | ForEach-Object {$_.Name})){if($name -cnotin @('reserve','return')){throw "Unknown free_space_minimum_gb key in lab-slots.json ($SlotsPath); the call is refused."}}
 $entry=$block.Value.PSObject.Properties[$Stage.ToLowerInvariant()]
 if(-not $entry){return $default}
 $value=$entry.Value
 if(($value -isnot [int] -and $value -isnot [long] -and $value -isnot [double] -and $value -isnot [decimal]) -or [double]::IsNaN([double]$value) -or [double]$value -le 0 -or [double]$value -gt 100000){throw "Invalid free-space minimum for $Stage in lab-slots.json ($SlotsPath); the call is refused."}
 if([double]$value -lt $defaults[$Stage]){throw "Invalid free-space minimum for $Stage in lab-slots.json ($SlotsPath): the lowest permitted value is $($defaults[$Stage]) GB; the call is refused."}
 [pscustomobject]@{Stage=$Stage;MinimumGB=[double]$value;Source='lab-slots.json'}
}

# The one measurement. Tests replace this function. It returns the free space of each volume that holds a disk file of the VM.
function Get-TestVmFreeSpace([guid]$VmId,[int]$TimeoutSeconds=120) {
 $job=Start-Job -ArgumentList ([string]$VmId) -ScriptBlock {
  param($id)
  $ErrorActionPreference='Stop'
  Import-Module Hyper-V -ErrorAction Stop
  $vm=Get-VM -Id $id
  $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  # The current disks, each checkpoint's disks and every parent disk in their chains.
  foreach($disk in @(@($vm.HardDrives)+@(Get-VMSnapshot -VM $vm|ForEach-Object {$_.HardDrives}))){
   $path=[string]$disk.Path
   for($depth=0;$path -and $depth -lt 64 -and $seen.Add($path);$depth++){$path=[string](Get-VHD -Path $path).ParentPath}
  }
  if(-not $seen.Count){throw 'No VM disk file found.'}
  foreach($root in @($seen|ForEach-Object {[IO.Path]::GetPathRoot([IO.Path]::GetFullPath($_)).ToUpperInvariant()}|Select-Object -Unique)){
   [pscustomobject]@{Volume=$root;FreeBytes=[long][IO.DriveInfo]::new($root).AvailableFreeSpace}
  }
 }
 try {
  if(-not (Wait-Job $job -Timeout $TimeoutSeconds)){throw 'Free-space measurement timeout.'}
  if($job.State -ne 'Completed'){throw 'Free-space measurement failed.'}
  @(Receive-Job $job -ErrorAction Stop)
 } finally {Remove-Job $job -Force -ErrorAction SilentlyContinue}
}

# Refuses below the minimum. The refusal names the volume, the measured free space and the minimum.
# A passed gate returns the measured value for the lease and the evidence.
function Assert-TestVmFreeSpace {
 param([Parameter(Mandatory)][guid]$VmId,[Parameter(Mandatory)][ValidateSet('Reserve','Return')][string]$Stage)
 $minimum=Get-TestVmFreeSpaceMinimum $Stage
 $volumes=@(Get-TestVmFreeSpace $VmId)
 if(-not $volumes.Count){throw "Free-space gate ($Stage) refused: no volume was measured."}
 foreach($volume in $volumes){
  if(-not $volume -or -not $volume.PSObject.Properties['Volume'] -or -not $volume.PSObject.Properties['FreeBytes'] -or -not [string]$volume.Volume -or $volume.FreeBytes -isnot [long] -or $volume.FreeBytes -lt 0){throw "Free-space gate ($Stage) refused: the measurement is not valid."}
 }
 $lowest=@($volumes|Sort-Object {[long]$_.FreeBytes})[0]
 $result=[pscustomobject]@{Stage=$Stage;Volume=[string]$lowest.Volume;FreeBytes=[long]$lowest.FreeBytes;FreeGB=[math]::Round([long]$lowest.FreeBytes/1GB,2);MinimumGB=$minimum.MinimumGB;MinimumSource=$minimum.Source;ObservedUtc=[datetime]::UtcNow.ToString('o')}
 if([long]$lowest.FreeBytes -lt [long]($minimum.MinimumGB*1GB)){
  throw ([string]::Format([Globalization.CultureInfo]::InvariantCulture,'Free-space gate ({0}) refused: volume {1} has {2:0.00} GB free; the minimum is {3:0.00} GB ({4}).',$Stage,$result.Volume,$result.FreeGB,$minimum.MinimumGB,$minimum.Source))
 }
 $result
}

function ConvertTo-TestVmFreeSpaceRecord($Measured) {
 [ordered]@{volume=$Measured.Volume;free_gb=$Measured.FreeGB;minimum_gb=$Measured.MinimumGB;minimum_source=$Measured.MinimumSource;observed_utc=$Measured.ObservedUtc}
}
