# Interrupted return may consume an independently approved, genuinely retained export (#410 item 1).
# Read-only: it never writes, moves or deletes any member of the frozen export.
function Assert-TestVmRetainedCustody([string]$Path,[string]$Runner,[string]$Name) {
 $acl=Get-Acl -LiteralPath $Path
 if($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $Runner -or -not $acl.AreAccessRulesProtected){throw "Retained $Name custody invalid."}
 foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){if($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin @($Runner,'S-1-5-18','S-1-5-32-544')){throw "Retained $Name ACL too broad."}}
}
function Confirm-TestVmRetainedExport($Descriptor) {
 $manifestFile=Read-TestVmProtectedEvidence $Descriptor.ManifestPath $Descriptor.ManifestHash
 $manifest=[Text.Encoding]::UTF8.GetString($manifestFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 if($manifest.Version -ne 1 -or $manifest.VmId -ne $Descriptor.VmId -or $manifest.Generation -ne $Descriptor.Generation -or $manifest.SessionId -cne $Descriptor.SessionId -or $manifest.RunId -cne $Descriptor.RunId -or $manifest.GuestRoot -cne $Descriptor.GuestRoot){throw 'Retained export manifest identity mismatch.'}
 $root=[IO.Path]::GetFullPath($Descriptor.Root).TrimEnd('\')+'\';$seen=@{}
 $runner=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 Assert-TestVmRetainedCustody $Descriptor.Root $runner 'root'
 foreach($member in $manifest.Members){
  if($member.RelativePath -match ':' -or [IO.Path]::IsPathRooted($member.RelativePath) -or $member.RelativePath -match '(^|[\\/])\.\.([\\/]|$)' -or $member.SHA256 -notmatch '^[A-Fa-f0-9]{64}$' -or [long]$member.Length -lt 0){throw 'Retained member declaration invalid.'}
  $path=[IO.Path]::GetFullPath((Join-Path $root $member.RelativePath));$key=$path.ToLowerInvariant()
  if(-not $path.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -or $seen.ContainsKey($key) -or $path -ieq $Descriptor.ManifestPath){throw 'Retained member containment/uniqueness invalid.'};$seen[$key]=$true
  $file=Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
  if(-not $file){throw 'Retained member missing.'}
  for($item=$file;$item;$item=$(if($item -is [IO.FileInfo]){$item.Directory}else{$item.Parent})){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Retained member reparse path.'}}
  Assert-TestVmRetainedCustody $path $runner 'member'
  if($file.PSIsContainer -or $file.Length -ne [long]$member.Length -or (Get-FileHash -LiteralPath $path).Hash -ine $member.SHA256){throw 'Retained actual member readback mismatch.'}
 }
 if($seen.Count -eq 0 -or @(Get-ChildItem -LiteralPath $root -Recurse -Force -File).Count -ne $seen.Count+1){throw 'Retained complete inventory mismatch.'}
 if(-not $seen.ContainsKey([IO.Path]::GetFullPath($Descriptor.RunManifestPath).ToLowerInvariant())){throw 'Original run receipt is not a retained verified member.'}
 $manifest
}
function Get-TestVmRetainedExportDescriptor($Record,$Lease,[hashtable]$Context) {
 if($Record.export_reuse_authority_ref -cne $Record.authority_ref -or $Record.guest_root -cne $Context.GuestRoot -or $Context.GuestRoot -cnotmatch '^C:\\ProgramData\\NaryaTestRuns\\[a-f0-9]{32}$'){throw 'Explicit retained-export authority and original GuestRoot required.'}
 $journal=Get-Content -LiteralPath (Join-Path (Get-TestVmStateRoot) "$($Lease.vm_id).json") -Raw|ConvertFrom-Json
 if($journal.State -cne 'Dirty' -or $journal.RunId -cne (Split-Path $Context.GuestRoot -Leaf) -or $journal.CheckpointId -ne $Lease.baseline_checkpoint_id -or [IO.Path]::GetFullPath($journal.Artifacts) -ine [IO.Path]::GetFullPath($Context.ArtifactsPath)){throw 'Original dirty run/return context mismatch.'}
 $root=[IO.Path]::GetFullPath($Record.export_root);$manifestPath=[IO.Path]::GetFullPath($Record.export_manifest_path)
 if(-not $manifestPath.StartsWith($root.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Retained manifest outside frozen export root.'}
 $descriptor=[pscustomobject]@{Root=$root;ManifestPath=$manifestPath;ManifestHash=$Record.export_manifest_hash;VmId=$Lease.vm_id;Generation=$Lease.generation;SessionId=$Lease.session;RunId=$Lease.run;GuestRoot=$Context.GuestRoot;RunManifestPath=[IO.Path]::GetFullPath((Join-Path $root $Record.export_run_manifest_relative_path))}
 $manifest=Confirm-TestVmRetainedExport $descriptor
 # Parse the run receipt from the exact bytes that pass its manifest member hash (#415).
 $runMember=@($manifest.Members|Where-Object {[IO.Path]::GetFullPath((Join-Path $descriptor.Root $_.RelativePath)) -ieq $descriptor.RunManifestPath})
 $runFile=Read-TestVmProtectedEvidence $descriptor.RunManifestPath $runMember[0].SHA256
 $run=[Text.Encoding]::UTF8.GetString($runFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $restoreFile=Read-TestVmProtectedEvidence $Record.restore_observation_path $Record.restore_observation_hash
 $restore=[Text.Encoding]::UTF8.GetString($restoreFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 if($run.VmId -ne $Lease.vm_id -or $run.CheckpointId -ne $Lease.baseline_checkpoint_id -or $run.GuestRoot -cne $Context.GuestRoot -or $run.Export -cne 'Succeeded' -or $run.Diagnostics -cne 'Succeeded'){throw 'Genuine pre-restore export/diagnostics receipt required.'}
 if($restore.VmId -ne $Lease.vm_id -or $restore.BaselineCheckpointId -ne $Lease.baseline_checkpoint_id -or $restore.Generation -ne $Lease.generation -or $restore.GuestRoot -cne $Context.GuestRoot -or $restore.RestoreObserved -isnot [bool] -or -not $restore.RestoreObserved -or $restore.ReadyObserved -isnot [bool] -or -not $restore.ReadyObserved -or $restore.VerifierDisposition -cne 'FailedOrUnverified' -or [datetime]::Parse($run.FinishedUtc).ToUniversalTime() -gt [datetime]::Parse($restore.ObservedUtc).ToUniversalTime() -or [datetime]::Parse($restore.ObservedUtc).ToUniversalTime() -gt [datetime]::Parse($Record.observed_utc).ToUniversalTime() -or [datetime]::Parse($manifest.ObservedUtc).ToUniversalTime() -gt [datetime]::Parse($Record.observed_utc).ToUniversalTime()){throw 'Actual partial-return provenance conflicts.'}
 $descriptor
}
