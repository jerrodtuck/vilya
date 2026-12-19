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
function Get-TestVmUnstartedRecoveryDescriptor($Record,$Lease,[hashtable]$Context,[string]$RecordHash) {
 if($Record.stage -cne 'BeforeGuestRoot' -or ($Context.ContainsKey('GuestRoot') -and $Context.GuestRoot) -or ($Record.PSObject.Properties['guest_root'] -and $Record.guest_root)){throw 'Unstarted recovery cannot invent or ignore GuestRoot.'}
 foreach($field in @('no_checkpoint','no_scenario','no_staging')){if($Record.$field -isnot [bool] -or $Record.$field -ne $true){throw 'Unstarted lifecycle proof ambiguous.'}}
 $journal=Get-Content -LiteralPath (Join-Path (Get-TestVmStateRoot) "$($Lease.vm_id).json") -Raw|ConvertFrom-Json
 if($journal.State -cne 'Clean' -or $journal.CheckpointId -ne $Lease.baseline_checkpoint_id){throw 'Unchanged approved Clean journal required.'}
 $terminalFile=Read-TestVmProtectedEvidence $Record.session_terminal_path $Record.session_terminal_hash
 $planFile=Read-TestVmProtectedEvidence $Record.session_plan_path $Record.session_plan_hash
 $preflight=Read-TestVmProtectedEvidence $Record.preflight_evidence_path $Record.preflight_evidence_hash
 $terminal=[Text.Encoding]::UTF8.GetString($terminalFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $plan=[Text.Encoding]::UTF8.GetString($planFile.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 $result=[Text.Encoding]::UTF8.GetString($preflight.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 if($terminal.VmId -ne $Lease.vm_id -or $terminal.GrantGeneration -ne $Lease.generation -or $terminal.SessionId -cne $Lease.session -or $terminal.RunId -cne $Lease.run -or $terminal.Pid -ne $Record.holder_pid -or $terminal.CanonicalReturnSucceeded -ne $false -or $terminal.OriginalError.Phase -cne 'Eligibility'){throw 'Session proof contradicts an unstarted lifecycle.'}
 if($plan.Version -ne 1 -or $plan.VmId -ne $Lease.vm_id -or $plan.BaselineCheckpointId -ne $Lease.baseline_checkpoint_id -or $plan.OwnerRepo -cne $Lease.owner_repo -or $plan.Issue -cne $Lease.issue -or $plan.SessionId -cne $Lease.session -or $plan.RunId -cne $Lease.run -or $plan.PreflightHash -ine $Record.preflight_script_hash){throw 'Original executed plan/run binding mismatch.'}
 if($result.VmId -ne $Lease.vm_id -or $result.CheckpointId -ne $Lease.baseline_checkpoint_id -or $result.Eligible -isnot [bool] -or $result.Eligible -ne $false -or $result.ReasonCode -notmatch '^[A-Za-z][A-Za-z0-9_.-]{0,63}$' -or -not $result.PSObject.Properties['FailureStage'] -or $result.FailureStage -or ($result.PSObject.Properties['ErrorClass'] -and $result.ErrorClass) -or [datetime]::Parse($result.ObservedUtc).ToUniversalTime() -gt [datetime]::Parse($Record.observed_utc).ToUniversalTime()){throw 'Genuine typed preflight refusal missing or ambiguous.'}
 [pscustomobject]@{Mode='Unstarted';Stage='BeforeGuestRoot';Disposition='PolicyRefusal';ReasonCode=$result.ReasonCode;Preflight=$preflight;Marker=$null;MarkerEvidence=$null;AdditionalEvidence=@($terminalFile);MarkerState='NotCreatedByController';MarkerPath=$null;ExceptionClass=$null;ErrorId=$null;AuthorityRef=$Record.authority_ref;RecordHash=$RecordHash;HostId=$Lease.host_id;VmId=$Lease.vm_id;BaselineId=$Lease.baseline_checkpoint_id;Generation=$Lease.generation;OwnerRepo=$Lease.owner_repo;Issue=$Lease.issue;Session=$Lease.session;Run=$Lease.run}
}
function Assert-TestVmHostExportPaths([string]$ArtifactsPath) {
 $base=[IO.Path]::GetFullPath($ArtifactsPath).TrimEnd('\')
 $directory=Join-Path $base ('prestage-return-'+('a'*32))
 if($directory.Length -gt 247 -or (Join-Path $directory 's999.evidence.tmp').Length -gt 259 -or (Join-Path $directory 'r.json.tmp').Length -gt 259){
  $error=[InvalidOperationException]::new('Protected host export exceeds native Windows PowerShell path budget.')
  $error.Data['TestVmReturnStage']='Export.PathBudget';throw $error
 }
}
function Export-TestVmPreStagingEvidence($Descriptor,[hashtable]$Context) {
 $exportStage='Export.Setup'
 try{
 Assert-TestVmHostExportPaths $Context.ArtifactsPath
 $base=[IO.Path]::GetFullPath($Context.ArtifactsPath)
 $directory=Join-Path $base ('prestage-return-'+[guid]::NewGuid().ToString('N'))
 for($ancestor=$base;$ancestor;$ancestor=Split-Path -Parent $ancestor){if(Test-Path -LiteralPath $ancestor){if((Get-Item -LiteralPath $ancestor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unsafe return export ancestor.'}}}
 New-Item -ItemType Directory -Path $directory -Force|Out-Null
 for($item=Get-Item -LiteralPath $directory -Force;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unsafe return export directory.'}}
 $exportStage='Export.ProtectDirectory'
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
 $acl=[Security.AccessControl.DirectorySecurity]::new();$acl.SetOwner($sid);$acl.SetAccessRuleProtection($true,$false)
 foreach($identity in @($sid.Value,'S-1-5-18','S-1-5-32-544')){$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($identity),'FullControl','ContainerInherit,ObjectInherit','None','Allow'))}
 [IO.Directory]::SetAccessControl($directory,$acl)
 $observedAcl=Get-Acl -LiteralPath $directory
 if($observedAcl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value -or -not $observedAcl.AreAccessRulesProtected){throw 'Export directory custody readback failed.'}
 # Each frozen source is checked again before its protected copy. Never emit raw source content in the receipt.
 $copied=@();$sourceIndex=0;$sources=@($Descriptor.Preflight,$Descriptor.Marker,$Descriptor.MarkerEvidence)
 if($Descriptor.PSObject.Properties['AdditionalEvidence']){$sources+=@($Descriptor.AdditionalEvidence)}
 foreach($item in $sources){
  if(-not $item){continue}
  $exportStage='Export.ReadEvidence'
  $current=Read-TestVmProtectedEvidence $item.Path $item.Hash
  if($sourceIndex -gt 999){throw 'Protected export source count exceeds finite layout.'}
  $destination=Join-Path $directory ('s'+$sourceIndex+'.evidence');$sourceIndex++
  $temporary="$destination.tmp"
  $exportStage='Export.CopyEvidence'
  $stream=[IO.File]::Open($temporary,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$stream.Write($current.Bytes,0,$current.Bytes.Length)}finally{$stream.Dispose()}
  Move-Item -LiteralPath $temporary -Destination $destination
  $exportStage='Export.ReadbackEvidence'
  if((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ine $item.Hash){throw 'Pre-staging source export readback failed.'}
  $copied+=@{source_path=$item.Path;sha256=$item.Hash;export_path=$destination}
 }
 $mode=if($Descriptor.PSObject.Properties['Mode']){$Descriptor.Mode}else{'PreStaging'}
 $stage=if($mode -eq 'Unstarted'){'BeforeGuestRoot'}else{'BeforeStaging'}
 if($mode -notin @('Unstarted','PreStaging')){throw 'Unsupported internal host-evidence disposition.'}
 $disposition=if($Descriptor.PSObject.Properties['Disposition']){$Descriptor.Disposition}else{'PreflightError'}
 $reason=if($Descriptor.PSObject.Properties['ReasonCode']){$Descriptor.ReasonCode}else{$Descriptor.ErrorId}
 $receipt=[ordered]@{version=1;mode=$mode;stage=$stage;disposition=$disposition;reason_code=$reason;scenario_ran=$false;host_id=$Descriptor.HostId;vm_id=$Descriptor.VmId;baseline_checkpoint_id=$Descriptor.BaselineId;generation=$Descriptor.Generation;owner_repo=$Descriptor.OwnerRepo;issue=$Descriptor.Issue;session=$Descriptor.Session;run=$Descriptor.Run;authority_ref=$Descriptor.AuthorityRef;reconciliation_hash=$Descriptor.RecordHash;marker_state=$Descriptor.MarkerState;marker_path=$Descriptor.MarkerPath;exception_class=$Descriptor.ExceptionClass;error_id=$Descriptor.ErrorId;sources=$copied;exported_utc=[datetime]::UtcNow.ToString('o')}
 $exportStage='Export.WriteReceipt'
 $bytes=[Text.Encoding]::UTF8.GetBytes(($receipt|ConvertTo-Json -Depth 8));$path=Join-Path $directory 'r.json';$temp="$path.tmp"
 $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
 $expected=(Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash
 Move-Item -LiteralPath $temp -Destination $path
 $exportStage='Export.ReadbackReceipt'
 if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $expected){throw 'Pre-staging receipt readback failed.'}
 $readback=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
 if($readback.mode -cne $mode -or $readback.vm_id -ne $Descriptor.VmId -or $readback.generation -ne $Descriptor.Generation){throw 'Pre-staging receipt invalid.'}
 }catch{$_.Exception.Data['TestVmReturnStage']=$exportStage;throw}
}
