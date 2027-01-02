# Frozen, data-only session admission. No secrets, prompts, reservation or VM mutation.
function Assert-TestVmSessionPrivatePath([string]$Path,[switch]$Directory) {
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if([bool]$item.PSIsContainer -ne [bool]$Directory){throw 'Session path kind mismatch.'}
 for($ancestor=$item;$ancestor;$ancestor=$(if($ancestor -is [IO.FileInfo]){$ancestor.Directory}else{$ancestor.Parent})){if($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Session reparse path refused.'}}
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;$acl=Get-Acl -LiteralPath $item.FullName
 if($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid){throw 'Session input owner mismatch.'}
 foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){if($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin @($sid,'S-1-5-18','S-1-5-32-544')){throw 'Session input custody is broad.'}}
 $item
}
function Assert-TestVmSessionScript([string]$Path,[string]$Hash,[string]$Role) {
 $file=Assert-TestVmSessionPrivatePath $Path
 if($file.Extension -ine '.ps1' -or (Get-FileHash -LiteralPath $file.FullName).Hash -ine $Hash){throw 'Session script pin mismatch.'}
 $tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
 if($errors.Count){throw 'Session script syntax rejected.'}
 $names=@($ast.ParamBlock.Parameters|ForEach-Object {$_.Name.VariablePath.UserPath})
 if($Role -eq 'Scenario'){
  foreach($name in @('PayloadPath','ResultsPath','SecretsPath')){if($names -notcontains $name){throw 'Scenario ABI mismatch.'}}
 }elseif($names.Count -ne 1 -or $names[0] -cne 'Context' -or $ast.ParamBlock.Parameters[0].StaticType -notin @([object],[hashtable],[System.Collections.IDictionary],[psobject])){throw 'Context-only session role ABI mismatch.'}
}
function Read-TestVmSessionPlan([string]$PlanPath,[string]$ApprovedPlanHash,[switch]$ActiveSession) {
 if($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1){throw 'Use native Windows PowerShell 5.1 for session admission.'}
 $file=Assert-TestVmSessionPrivatePath $PlanPath
 if($file.Length -gt 1MB -or $ApprovedPlanHash -notmatch '^[A-Fa-f0-9]{64}$' -or (Get-FileHash -LiteralPath $file.FullName).Hash -ine $ApprovedPlanHash){throw 'Independently approved plan pin missing or changed.'}
 $plan=Get-Content -LiteralPath $file.FullName -Raw|ConvertFrom-Json
 $allowed=@('Version','HostId','VmId','VmName','NamePrefix','BaselineCheckpointId','BaselineCheckpointName','OwnerRepo','Issue','SessionId','RunId','ArtifactsPath','DeadlineUtc','ExpiresUtc','PreflightTimeoutSeconds','ScenarioTimeoutSeconds','OperationTimeoutSeconds','BootTimeoutSeconds','ReturnTimeoutSeconds','ScenarioPhaseTimeoutSeconds','AuthorityRef','ReturnAuthorityRef','GuestConsentAuthorityRef','RecoveryAuthorityRef','SourcePins','PreflightPath','PreflightHash','ScenarioPath','ScenarioHash','PayloadPath','PayloadFiles','VerifierPath','VerifierHash','ContinuationProbePath','ContinuationProbeHash','ContinuationScenarioPath','ContinuationScenarioHash','MaxContinuationCount','RestartDeadlineUtc','ContinuationAttendanceRef','CheckpointName','BuildId','CredentialPath','Network')
 foreach($name in $plan.PSObject.Properties.Name){if($allowed -notcontains $name){throw 'Unknown session plan field.'}}
 if($plan.Version -ne 1 -or $plan.HostId -cne $env:COMPUTERNAME -or [guid]$plan.VmId -eq [guid]::Empty -or [guid]$plan.BaselineCheckpointId -eq [guid]::Empty){throw 'Session target identity invalid.'}
 foreach($name in @('VmName','BaselineCheckpointName','OwnerRepo','Issue','SessionId','RunId','AuthorityRef','ReturnAuthorityRef','GuestConsentAuthorityRef','CheckpointName','BuildId')){if(-not $plan.$name -or [string]$plan.$name -match '[\r\n\x00]'){throw 'Required bounded session identity/authority missing.'}}
 if(-not $plan.PSObject.Properties['NamePrefix']){throw 'Frozen literal NamePrefix is required before host entry.'}
 Assert-TestVmNameAllowed $plan.VmName $plan.NamePrefix
 $now=[datetime]::UtcNow;$deadline=[datetime]::Parse($plan.DeadlineUtc).ToUniversalTime();$expiry=[datetime]::Parse($plan.ExpiresUtc).ToUniversalTime()
 if($deadline -le $now -or $expiry -le $deadline -or ($expiry-$now).TotalHours -gt 24){throw 'Session finite deadline/lease invalid.'}
 foreach($name in @('PreflightTimeoutSeconds','ScenarioTimeoutSeconds','OperationTimeoutSeconds','BootTimeoutSeconds','ReturnTimeoutSeconds','ScenarioPhaseTimeoutSeconds')){if([int]$plan.$name -lt 1 -or [int]$plan.$name -gt 86400){throw 'Session phase ceiling invalid.'}}
 # Optional (#436): a run is networked only if it asks. The network step needs more operations.
 $networked=0
 if($plan.PSObject.Properties['Network']){
  $block=$plan.Network
  if($block -isnot [pscustomobject] -or @($block.PSObject.Properties).Count -ne 1 -or -not $block.PSObject.Properties['request'] -or $block.request -isnot [string]){throw 'Session network block needs one text value, request.'}
  Assert-TestVmNetworkRequest $block.request;$networked=1
 }
 $minimum=$plan.PreflightTimeoutSeconds+$plan.ScenarioPhaseTimeoutSeconds+$plan.ReturnTimeoutSeconds+4L*$plan.OperationTimeoutSeconds+$plan.BootTimeoutSeconds
 if($plan.ScenarioPhaseTimeoutSeconds -lt $plan.ScenarioTimeoutSeconds+(4L+3L*$networked)*$plan.OperationTimeoutSeconds+2L*$plan.BootTimeoutSeconds -or ($deadline-$now).TotalSeconds -le $minimum -or $plan.ReturnTimeoutSeconds -le 6L*$plan.OperationTimeoutSeconds -or ($deadline-$now).TotalSeconds -le $plan.ReturnTimeoutSeconds+$plan.PreflightTimeoutSeconds){throw 'Session timing cannot enclose preflight and checked return.'}
 $required=@(Get-ChildItem -LiteralPath $PSScriptRoot -File|Where-Object {$_.Name -like 'TestVm.*.ps1' -or $_.Name -in @('TestVm.Session.Native.cs','Invoke-TestVmSession.ps1','Checkpoint-TestVm.ps1')}|ForEach-Object {$_.Name})
 foreach($name in $required){$property=$plan.SourcePins.PSObject.Properties[$name];if(-not $property -or (Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $name)).Hash -ine $property.Value){throw 'Canonical session source pin mismatch.'}}
 foreach($role in @('Preflight','Verifier','Scenario')){Assert-TestVmSessionScript $plan.($role+'Path') $plan.($role+'Hash') $(if($role -eq 'Scenario'){'Scenario'}else{'Context'})}
 $payload=Assert-TestVmSessionPrivatePath $plan.PayloadPath -Directory
 if(@(Get-ChildItem -LiteralPath $payload.FullName -Recurse -Force|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Payload reparse entry refused.'}
 $actual=@(Get-ChildItem -LiteralPath $payload.FullName -Recurse -Force -File)
 if(@($plan.PayloadFiles|ForEach-Object {$_.Path.ToLowerInvariant()}|Select-Object -Unique).Count -ne @($plan.PayloadFiles).Count){throw 'Duplicate payload manifest member.'}
 if($actual.Count -ne @($plan.PayloadFiles).Count -or $actual.Count -eq 0){throw 'Exact payload manifest mismatch.'}
 foreach($entry in $plan.PayloadFiles){
  if([IO.Path]::IsPathRooted($entry.Path) -or $entry.Path -match '(^|[\\/])\.\.([\\/]|$)'){throw 'Payload traversal refused.'}
  $p=Assert-TestVmSessionPrivatePath (Join-Path $payload.FullName $entry.Path)
  if($actual.FullName -notcontains $p.FullName -or (Get-FileHash -LiteralPath $p.FullName).Hash -ine $entry.Hash){throw 'Payload pin mismatch.'}
 }
 # Admission refuses a too-long plan artifacts path before the reservation (#427).
 Assert-TestVmArtifactsPath ([string]$plan.ArtifactsPath) Session
 if([IO.Path]::GetFullPath($plan.ArtifactsPath).StartsWith($payload.FullName.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Session artifacts must be outside payload.'}
 if(Test-Path -LiteralPath $plan.ArtifactsPath){if(-not $ActiveSession){throw 'Session artifacts must be a new private per-run directory.'};$null=Assert-TestVmSessionPrivatePath $plan.ArtifactsPath -Directory}
 $null=Assert-TestVmSessionPrivatePath (Split-Path ([IO.Path]::GetFullPath($plan.ArtifactsPath)) -Parent) -Directory
 if($plan.PSObject.Properties['ContinuationProbePath']){
  if($plan.MaxContinuationCount -ne 1 -or -not $plan.ContinuationAttendanceRef -or [datetime]::Parse($plan.RestartDeadlineUtc).ToUniversalTime() -ge $deadline){throw 'Finite continuation authority/deadline invalid.'}
  Assert-TestVmSessionScript $plan.ContinuationProbePath $plan.ContinuationProbeHash Context
  Assert-TestVmSessionScript $plan.ContinuationScenarioPath $plan.ContinuationScenarioHash Scenario
 }elseif(@($plan.PSObject.Properties.Name|Where-Object {$_ -like 'Continuation*' -or $_ -in @('MaxContinuationCount','RestartDeadlineUtc')}).Count){throw 'Partial/unsupported continuation declaration.'}
 $plan
}
function Get-TestVmSessionAdmission($Plan) {
 # A caller with the host right continues here. An Administrator who is not elevated and has no such right
 # gets the elevated child. Each other caller is refused (#414).
 $right=Test-TestVmHostRight
 if(-not $right -and -not (Get-TestVmHostToken).DenyOnlyAdministrator){Assert-TestVmHostRight}
 if($right){
  $context=@{VmId=[guid]$Plan.VmId;VmName=$Plan.VmName;CheckpointName=$Plan.BaselineCheckpointName}
  $identity=Invoke-TestVmOperation Inspect $context $Plan.OperationTimeoutSeconds
  if($identity.Id -ne [guid]$Plan.VmId -or $identity.CheckpointId -ne [guid]$Plan.BaselineCheckpointId -or $identity.State -ne 'Running'){throw 'Current available VM/baseline not exact running target.'}
  $path=Get-TestVmLeasePath ([guid]$Plan.VmId)
  if(Test-Path -LiteralPath $path){if((Get-TestVmReservation ([guid]$Plan.VmId)).state -ne 'Available'){throw 'Current VM reservation unavailable.'}}
  $journal=Join-Path (Get-TestVmStateRoot) "$($Plan.VmId).json"
  $state=Get-Content -LiteralPath $journal -Raw|ConvertFrom-Json
  if($state.State -ne 'Clean' -or $state.CheckpointId -ne $Plan.BaselineCheckpointId){throw 'Known clean approved baseline journal required.'}
 }
 [pscustomobject]@{NativePrevalidation='Passed';RequiresElevation=(-not $right);Inventory=$(if($right){'Verified'}else{'RequiresAuthorizedHostEntry'});VmId=$Plan.VmId;SessionId=$Plan.SessionId;SecretsRead=$false;ReservationCreated=$false}
}
