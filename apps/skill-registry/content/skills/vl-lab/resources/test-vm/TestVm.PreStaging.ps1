# Only Resume constructs this descriptor after its independently approved record checks.
function Read-TestVmProtectedEvidence([string]$Path,[string]$ExpectedHash) {
 $file=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($file.PSIsContainer -or $file.Length -gt 1MB){throw 'Invalid bounded observation file.'}
 for($item=$file;$item;$item=$(if($item -is [IO.FileInfo]){$item.Directory}else{$item.Parent})){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unsafe observation path.'}}
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;$acl=Get-Acl -LiteralPath $file.FullName
 if($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid -or -not $acl.AreAccessRulesProtected){throw 'Observation custody invalid.'}
 foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){if($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin @($sid,'S-1-5-18','S-1-5-32-544')){throw 'Broad observation ACL.'}}
 $bytes=[IO.File]::ReadAllBytes($file.FullName);$hash=[Security.Cryptography.SHA256]::Create()
 try{$actual=([BitConverter]::ToString($hash.ComputeHash($bytes))).Replace('-','')}finally{$hash.Dispose()}
 if($ExpectedHash -notmatch '^[a-fA-F0-9]{64}$' -or $actual -ine $ExpectedHash){throw 'Observation changed.'}
 [pscustomobject]@{Path=$file.FullName;Hash=$actual;Bytes=$bytes}
}
function Get-TestVmPreStagingDescriptor($Record,$Lease,[hashtable]$Context,[string]$RecordHash,[datetime]$HolderBoundary) {
 if($Record.stage -cne 'BeforeStaging'){throw 'Conflicting pre-staging evidence.'}
 $preflight=Read-TestVmProtectedEvidence $Record.preflight_evidence_path $Record.preflight_evidence_hash
 $marker=Read-TestVmProtectedEvidence $Record.marker_observation_path $Record.marker_observation_hash
 $pre=[Text.Encoding]::UTF8.GetString($preflight.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $observation=[Text.Encoding]::UTF8.GetString($marker.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 foreach($property in $pre.PSObject.Properties.Name){if($property -notin @('host_id','vm_id','baseline_checkpoint_id','generation','run','stage','staging_started','exception_class','error_id','observed_utc')){throw 'Unsanitized preflight observation fields.'}}
 foreach($property in $observation.PSObject.Properties.Name){if($property -notin @('host_id','vm_id','baseline_checkpoint_id','generation','run','source','marker_state','marker_path','observed_utc','content_sha256')){throw 'Unsanitized marker observation fields.'}}
 foreach($item in @($pre,$observation)){
  if($item.host_id -cne $Lease.host_id -or $item.vm_id -ne $Lease.vm_id -or $item.baseline_checkpoint_id -ne $Lease.baseline_checkpoint_id -or $item.generation -ne $Lease.generation -or $item.run -cne $Lease.run){throw 'Pre-staging observation identity mismatch.'}
 }
 if([datetime]::Parse($pre.observed_utc).ToUniversalTime() -lt $HolderBoundary -or [datetime]::Parse($pre.observed_utc).ToUniversalTime() -gt [datetime]::UtcNow){throw 'Preflight observation time invalid.'}
 if($pre.stage -cne 'BeforeStaging' -or $pre.staging_started -isnot [bool] -or $pre.staging_started -ne $false -or $pre.exception_class -notin @('RuntimeException','MethodInvocationException','ParameterBindingException','CommandNotFoundException','InvalidOperationException','Other') -or $pre.error_id -notin @('HostPreflightFailure','ParameterBinding','CommandNotFound','MethodInvocation','Unknown')){throw 'Preflight observation missing or ambiguous.'}
 if($observation.marker_path -cne $Record.owned_marker_path -or $observation.source -cne 'OwnedGuestRead' -or $observation.marker_state -notin @('Present','Absent') -or -not $observation.marker_path -or [datetime]::Parse($observation.observed_utc).ToUniversalTime() -lt $HolderBoundary -or [datetime]::Parse($observation.observed_utc).ToUniversalTime() -gt [datetime]::UtcNow){throw 'Actual guest marker observation required.'}
 if($observation.marker_state -eq 'Absent' -and $observation.PSObject.Properties['content_sha256'] -and $observation.content_sha256){throw 'Conflicting absent marker evidence.'}
 $markerEvidence=$null
 if($observation.marker_state -eq 'Present'){if($observation.content_sha256 -ine $Record.marker_evidence_hash){throw 'Existing marker evidence binding mismatch.'};$markerEvidence=Read-TestVmProtectedEvidence $Record.marker_evidence_path $Record.marker_evidence_hash}
 [pscustomobject]@{Preflight=$preflight;Marker=$marker;MarkerEvidence=$markerEvidence;MarkerState=$observation.marker_state;MarkerPath=$observation.marker_path;ExceptionClass=$pre.exception_class;ErrorId=$pre.error_id;AuthorityRef=$Record.authority_ref;RecordHash=$RecordHash;HostId=$Lease.host_id;VmId=$Lease.vm_id;BaselineId=$Lease.baseline_checkpoint_id;Generation=$Lease.generation;OwnerRepo=$Lease.owner_repo;Issue=$Lease.issue;Session=$Lease.session;Run=$Lease.run}
}
# Explicit Resume mode for a return that failed before any GuestRoot or guest staging existed (#425).
# It takes host-only evidence in the session's Unstarted descriptor shape. Only Resume calls it, after its record checks.
function Get-TestVmUnstartedReturnDescriptor($Record,$Lease,[hashtable]$Context,[string]$RecordHash,[datetime]$HolderBoundary) {
 if($Record.stage -cne 'BeforeGuestRoot'){throw 'Unstarted return requires stage BeforeGuestRoot.'}
 if(@($Record.PSObject.Properties.Name|Where-Object {$_ -ceq 'guest_root' -or $_ -clike 'boot_*' -or $_ -clike 'startup_safety_*' -or $_ -clike '*marker*'}).Count){throw 'Unstarted return refuses guest root, marker or boot evidence.'}
 if($Context.ContainsKey('GuestRoot')){throw 'Unstarted return refuses a caller GuestRoot.'}
 # A Clean journal at the lease baseline proves that the runner wrote nothing to the guest.
 $journalPath=Join-Path (Get-TestVmStateRoot) "$($Lease.vm_id).json"
 if(-not (Test-Path -LiteralPath $journalPath)){throw 'Unstarted return refuses an absent journal.'}
 $journal=Get-Content -LiteralPath $journalPath -Raw|ConvertFrom-Json
 if($journal.State -cne 'Clean'){throw 'Unstarted return requires a Clean journal.'}
 if([string]$journal.CheckpointId -ne [string]$Lease.baseline_checkpoint_id){throw 'Unstarted return journal baseline mismatch.'}
 $observationFile=Read-TestVmProtectedEvidence $Record.unstarted_observation_path $Record.unstarted_observation_hash
 $observation=[Text.Encoding]::UTF8.GetString($observationFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 # The session's own unstarted-observation.json has exactly this field set.
 foreach($property in $observation.PSObject.Properties.Name){if($property -cnotin @('version','host_id','vm_id','baseline_checkpoint_id','generation','run','stage','disposition','reason_code','product_evidence_path','product_evidence_hash','observed_utc')){throw 'Unsanitized unstarted observation fields.'}}
 if($observation.version -ne 1 -or $observation.host_id -cne $Lease.host_id -or $observation.vm_id -ne $Lease.vm_id -or $observation.baseline_checkpoint_id -ne $Lease.baseline_checkpoint_id -or $observation.generation -ne $Lease.generation -or $observation.run -cne $Lease.run){throw 'Unstarted observation identity mismatch.'}
 if($observation.stage -cne 'BeforeGuestRoot'){throw 'Unstarted observation stage must be BeforeGuestRoot.'}
 $observed=[datetime]::Parse($observation.observed_utc).ToUniversalTime()
 if($observed -lt $HolderBoundary -or $observed -gt [datetime]::UtcNow){throw 'Unstarted observation time invalid.'}
 if($observation.disposition -cnotin @('PolicyRefusal','PreflightError') -or [string]$observation.reason_code -cnotmatch '^[A-Za-z][A-Za-z0-9_.-]{0,63}$'){throw 'Unstarted observation disposition or reason invalid.'}
 $additional=@()
 if($Record.PSObject.Properties['additional_evidence']){
  $entries=@($Record.additional_evidence)
  if($entries.Count -gt 4){throw 'Too many added unstarted evidence files.'}
  foreach($entry in $entries){
   if(@($entry.PSObject.Properties.Name|Where-Object {$_ -cnotin @('path','hash')}).Count){throw 'Unsanitized added unstarted evidence entry.'}
   $additional+=Read-TestVmProtectedEvidence $entry.path $entry.hash
  }
 }
 [pscustomobject]@{Mode='Unstarted';Disposition=$observation.disposition;ReasonCode=$observation.reason_code;Preflight=$observationFile;Marker=$null;MarkerEvidence=$null;AdditionalEvidence=$additional;MarkerState='NotCreatedByController';MarkerPath=$null;ExceptionClass=$null;ErrorId=$null;AuthorityRef=$Record.authority_ref;RecordHash=$RecordHash;HostId=$Lease.host_id;VmId=$Lease.vm_id;BaselineId=$Lease.baseline_checkpoint_id;Generation=$Lease.generation;OwnerRepo=$Lease.owner_repo;Issue=$Lease.issue;Session=$Lease.session;Run=$Lease.run;VerifierGuestRoot=(New-TestVmVerifierGuestRoot)}
}
# Same run-folder shape as the runner. No run staged this folder, so the verifier's GuestRootAbsent check can pass.
function New-TestVmVerifierGuestRoot {'C:\ProgramData\NaryaTestRuns\'+[guid]::NewGuid().ToString('N')}
function Export-TestVmPreStagingEvidence($Descriptor,[hashtable]$Context) {
 $base=[IO.Path]::GetFullPath($Context.ArtifactsPath)
 $directory=Join-Path $base ('prestage-return-'+[guid]::NewGuid().ToString('N'))
 for($ancestor=$base;$ancestor;$ancestor=Split-Path -Parent $ancestor){if(Test-Path -LiteralPath $ancestor){if((Get-Item -LiteralPath $ancestor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unsafe return export ancestor.'}}}
 New-Item -ItemType Directory -Path $directory -Force|Out-Null
 for($item=Get-Item -LiteralPath $directory -Force;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unsafe return export directory.'}}
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
 $acl=[Security.AccessControl.DirectorySecurity]::new();$acl.SetOwner($sid);$acl.SetAccessRuleProtection($true,$false)
 foreach($identity in @($sid.Value,'S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($identity),'FullControl','ContainerInherit,ObjectInherit','None','Allow'))}
 [IO.Directory]::SetAccessControl($directory,$acl)
 # Each frozen source is checked again before its protected copy. Never emit raw source content in the receipt.
 $copied=@();$sources=@($Descriptor.Preflight,$Descriptor.Marker,$Descriptor.MarkerEvidence)
 if($Descriptor.PSObject.Properties['AdditionalEvidence']){$sources+=@($Descriptor.AdditionalEvidence)}
 foreach($item in $sources){
  if(-not $item){continue}
  $current=Read-TestVmProtectedEvidence $item.Path $item.Hash
  $destination=Join-Path $directory ('prestage-source-'+[guid]::NewGuid().ToString('N')+'.evidence')
  $temporary="$destination.tmp"
  [IO.File]::WriteAllBytes($temporary,$current.Bytes);Move-Item -LiteralPath $temporary -Destination $destination
  if((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ine $item.Hash){throw 'Pre-staging source export readback failed.'}
  $copied+=@{source_path=$item.Path;sha256=$item.Hash;export_path=$destination}
 }
 $mode=if($Descriptor.PSObject.Properties['Mode']){$Descriptor.Mode}else{'PreStaging'}
 $stage=if($mode -eq 'Unstarted'){'BeforeGuestRoot'}else{'BeforeStaging'}
 if($mode -notin @('Unstarted','PreStaging')){throw 'Unsupported internal host-evidence disposition.'}
 $disposition=if($Descriptor.PSObject.Properties['Disposition']){$Descriptor.Disposition}else{'PreflightError'}
 $reason=if($Descriptor.PSObject.Properties['ReasonCode']){$Descriptor.ReasonCode}else{$Descriptor.ErrorId}
 $receipt=[ordered]@{version=1;mode=$mode;stage=$stage;disposition=$disposition;reason_code=$reason;scenario_ran=$false;host_id=$Descriptor.HostId;vm_id=$Descriptor.VmId;baseline_checkpoint_id=$Descriptor.BaselineId;generation=$Descriptor.Generation;owner_repo=$Descriptor.OwnerRepo;issue=$Descriptor.Issue;session=$Descriptor.Session;run=$Descriptor.Run;authority_ref=$Descriptor.AuthorityRef;reconciliation_hash=$Descriptor.RecordHash;marker_state=$Descriptor.MarkerState;marker_path=$Descriptor.MarkerPath;exception_class=$Descriptor.ExceptionClass;error_id=$Descriptor.ErrorId;sources=$copied;exported_utc=[datetime]::UtcNow.ToString('o')}
 if($Descriptor.PSObject.Properties['VerifierGuestRoot']){$receipt.verifier_guest_root=$Descriptor.VerifierGuestRoot;$receipt.verifier_guest_root_kind='PlaceholderNeverStaged'}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($receipt|ConvertTo-Json -Depth 8));$path=Join-Path $directory ('prestage-return-'+[guid]::NewGuid().ToString('N')+'.json');$temp="$path.tmp"
 [IO.File]::WriteAllBytes($temp,$bytes);$expected=(Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash
 Move-Item -LiteralPath $temp -Destination $path
 if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $expected){throw 'Pre-staging receipt readback failed.'}
 $readback=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
 if($readback.mode -cne $mode -or $readback.vm_id -ne $Descriptor.VmId -or $readback.generation -ne $Descriptor.Generation){throw 'Pre-staging receipt invalid.'}
}
