function New-TestVmSessionDirectory([string]$Path) {
 New-Item -ItemType Directory -Path $Path -ErrorAction Stop|Out-Null
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User;$acl=[Security.AccessControl.DirectorySecurity]::new()
 $acl.SetOwner($sid);$acl.SetAccessRuleProtection($true,$false)
 foreach($id in @($sid.Value,'S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($id),'FullControl','ContainerInherit,ObjectInherit','None','Allow'))}
 [IO.Directory]::SetAccessControl($Path,$acl)
}
function Write-TestVmSessionJson([string]$Path,$Value) {
 $temporary="$Path.$([guid]::NewGuid().ToString('N')).tmp"
 [IO.File]::WriteAllText($temporary,($Value|ConvertTo-Json -Depth 16),[Text.UTF8Encoding]::new($false))
 Protect-TestVmSessionFile $temporary
 try{if(Test-Path -LiteralPath $Path){[IO.File]::Replace($temporary,$Path,[NullString]::Value)}else{[IO.File]::Move($temporary,$Path)}}finally{if(Test-Path -LiteralPath $temporary){Remove-Item -LiteralPath $temporary}}
}
function Protect-TestVmSessionFile([string]$Path) {
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User;$acl=[Security.AccessControl.FileSecurity]::new();$acl.SetOwner($sid);$acl.SetAccessRuleProtection($true,$false)
 foreach($id in @($sid.Value,'S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($id),'FullControl','Allow'))}
 [IO.File]::SetAccessControl($Path,$acl)
}
function Set-TestVmSessionPhase($State,[string]$Phase,[int]$LimitSeconds) {
 $State.Sequence++;$State.Phase=$Phase
 Write-TestVmSessionJson (Join-Path $State.Plan.ArtifactsPath 'phase.json') @{ControllerId=$State.ControllerId;VmId=$State.Plan.VmId;SessionId=$State.Plan.SessionId;RunId=$State.Plan.RunId;Pid=$PID;Phase=$Phase;Sequence=$State.Sequence;Ticks=[Diagnostics.Stopwatch]::GetTimestamp();Frequency=[Diagnostics.Stopwatch]::Frequency;LimitSeconds=$LimitSeconds;ObservedUtc=[datetime]::UtcNow.ToString('o')}
}
function Invoke-TestVmSessionRole([string]$Path,[hashtable]$Context,[int]$TimeoutSeconds) {
 $deadline=[datetime]::Parse($Context.DeadlineUtc).ToUniversalTime()
 if($Context.ContainsKey('InternalPhaseDeadlineUtc')){$phaseEnd=[datetime]::Parse($Context.InternalPhaseDeadlineUtc).ToUniversalTime();if($phaseEnd -lt $deadline){$deadline=$phaseEnd}}
 $remaining=($deadline-[datetime]::UtcNow).TotalSeconds
 if($remaining -le 0){throw 'Session role deadline expired.'}
 $limit=[int][math]::Min($remaining,$TimeoutSeconds);$Context.PhaseDeadlineUtc=[datetime]::UtcNow.AddSeconds($limit).ToString('o')
 $job=Start-Job -ArgumentList $Path,$Context -ScriptBlock {param($path,$context) & $path -Context $context}
 try{
  if(-not (Wait-Job $job -Timeout $limit) -or $job.State -ne 'Completed'){throw 'Session role failed or exceeded finite deadline.'}
  @(Receive-Job $job -ErrorAction Stop)
 }finally{Remove-Job $job -Force -ErrorAction Stop}
}
function Read-TestVmSessionRoleResult($Output,[hashtable]$Context,[switch]$Continuation) {
 if(@($Output).Count -ne 1){throw 'Exactly one structured product result required.'};$value=@($Output)[0]
 $required=if($Continuation){@('Disposition','ReasonCode','ObservedUtc','EvidencePath','EvidenceHash')}else{@('Eligible','ReasonCode','ObservedUtc','EvidencePath','EvidenceHash')}
 $keys=@($value.PSObject.Properties.Name|Where-Object {$_ -notin @('PSComputerName','RunspaceId','PSShowComputerName')})
 if($keys.Count -ne $required.Count -or @($keys|Where-Object {$required -notcontains $_}).Count){throw 'Unknown product result fields.'}
 if($Continuation){if($value.Disposition -notin @('RestartRequired','Continue','Refuse')){throw 'Unknown continuation disposition.'}}
 elseif($value.Eligible -isnot [bool]){throw 'Eligibility must be Boolean.'}
 if($value.ReasonCode -notmatch '^[A-Za-z][A-Za-z0-9_.-]{0,63}$' -or [datetime]::Parse($value.ObservedUtc).ToUniversalTime() -gt [datetime]::UtcNow){throw 'Product result reason/time invalid.'}
 $path=[IO.Path]::GetFullPath($value.EvidencePath);$root=[IO.Path]::GetFullPath($Context.ArtifactsPath).TrimEnd('\')+'\'
 if(-not $path.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)){throw 'Product evidence outside phase custody.'}
 $null=Assert-TestVmSessionPrivatePath $path
 if((Get-FileHash -LiteralPath $path).Hash -ine $value.EvidenceHash){throw 'Product evidence readback mismatch.'}
 $value
}
function New-TestVmFirstExport($Plan,$Grant,[hashtable]$Context) {
 $root=Join-Path $Plan.ArtifactsPath 'first-export';New-TestVmSessionDirectory $root
 $members=@()
 foreach($file in Get-ChildItem -LiteralPath $Context.ArtifactsPath -Recurse -Force -File){
  $null=Assert-TestVmSessionPrivatePath $file.FullName
  $relative=$file.FullName.Substring($Context.ArtifactsPath.TrimEnd('\').Length+1)
  $destination=Join-Path $root $relative;$parent=Split-Path $destination
  if(-not(Test-Path -LiteralPath $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
  if($relative -ieq 'manifest.json'){throw 'First-export manifest name collides with original evidence.'}
  [IO.File]::Copy($file.FullName,$destination,$false);Protect-TestVmSessionFile $destination
  $sourceHash=(Get-FileHash -LiteralPath $file.FullName).Hash
  if((Get-FileHash -LiteralPath $destination).Hash -ine $sourceHash){throw 'Immutable first export copy mismatch.'}
  $members+=@{RelativePath=$relative.Replace('\','/');SHA256=$sourceHash;Length=[long]$file.Length}
 }
 if(-not $members.Count){throw 'First export cannot be empty.'}
 $path=Join-Path $root 'manifest.json'
 Write-TestVmSessionJson $path @{Version=1;VmId=$Plan.VmId;SessionId=$Plan.SessionId;RunId=$Plan.RunId;GuestRoot=$Context.GuestRoot;Generation=[long]$Grant.Generation;ObservedUtc=[datetime]::UtcNow.ToString('o');Members=$members}
 $Context.FirstExportPath=$root;$Context.FirstExportManifestPath=$path;$Context.FirstExportManifestHash=(Get-FileHash -LiteralPath $path).Hash
 Assert-TestVmFirstExport $Plan $Grant $Context
}
function Assert-TestVmFirstExport($Plan,$Grant,[hashtable]$Context) {
 $null=Assert-TestVmSessionPrivatePath $Context.FirstExportManifestPath
 if((Get-FileHash -LiteralPath $Context.FirstExportManifestPath).Hash -ine $Context.FirstExportManifestHash){throw 'First-export manifest changed.'}
 $manifest=Get-Content -LiteralPath $Context.FirstExportManifestPath -Raw|ConvertFrom-Json
 if($manifest.Version -ne 1 -or $manifest.VmId -ne $Plan.VmId -or $manifest.SessionId -cne $Plan.SessionId -or $manifest.RunId -cne $Plan.RunId -or $manifest.Generation -ne $Grant.Generation -or $manifest.GuestRoot -cne $Context.GuestRoot){throw 'First-export identity mismatch.'}
 $root=[IO.Path]::GetFullPath($Context.FirstExportPath).TrimEnd('\')+'\'
 if(@($manifest.Members.RelativePath|Select-Object -Unique).Count -ne @($manifest.Members).Count -or @(Get-ChildItem -LiteralPath $Context.FirstExportPath -Recurse -Force -File).Count -ne @($manifest.Members).Count+1){throw 'First-export inventory mismatch.'}
 foreach($member in $manifest.Members){
  if([IO.Path]::IsPathRooted($member.RelativePath) -or $member.RelativePath -match '(^|[\\/])\.\.([\\/]|$)'){throw 'First-export traversal rejected.'}
  $path=[IO.Path]::GetFullPath((Join-Path $root $member.RelativePath))
  if(-not $path.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)){throw 'First-export containment failed.'}
  $file=Assert-TestVmSessionPrivatePath $path
  if($file.Length -ne $member.Length -or (Get-FileHash -LiteralPath $path).Hash -ine $member.SHA256){throw 'First-export member readback changed.'}
 }
 $Context.FirstExportMembers=@($manifest.Members)
}
