# Administrator-reviewed allowlist admission. Caller requests carry IDs, never code or paths.
Set-StrictMode -Version Latest
function Assert-TestVmLabAcl($Acl,[bool]$Exact) {
 $trusted=@('S-1-5-18','S-1-5-32-544')
 if($Exact){
  if(-not $Acl.AreAccessRulesProtected -or $Acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -notin $trusted){throw 'Lab administrator custody required.'}
  $forbidden=[Security.AccessControl.FileSystemRights]'Write,Delete,DeleteSubdirectoriesAndFiles,ChangePermissions,TakeOwnership'
 }else{$forbidden=[Security.AccessControl.FileSystemRights]'Delete,DeleteSubdirectoriesAndFiles,ChangePermissions,TakeOwnership'}
 foreach($rule in $Acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){if(($rule.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0){continue};if($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin $trusted -and ($rule.FileSystemRights -band $forbidden)){throw 'Lab trusted path is caller mutable.'}}
}
function Assert-TestVmLabProtectedPath([string]$Path,[switch]$Directory) {
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if([bool]$item.PSIsContainer -ne [bool]$Directory){throw 'Lab path kind mismatch.'}
 for($node=$item;$node;$node=$(if($node -is [IO.FileInfo]){$node.Directory}else{$node.Parent})){
  if($node.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Lab reparse path refused.'}
  $acl=Get-Acl -LiteralPath $node.FullName
  Assert-TestVmLabAcl $acl ($node.FullName -eq $item.FullName)
 }
 $item
}
function Read-TestVmLabPinnedJson([string]$Path,[string]$Hash) {
 if($Hash -notmatch '^[A-Fa-f0-9]{64}$'){throw 'Independent approval digest required.'}
 $file=Assert-TestVmLabProtectedPath $Path
 if($file.Length -gt 1048576 -or (Get-FileHash -LiteralPath $file.FullName).Hash -ine $Hash){throw 'Lab independently approved bytes changed.'}
 Get-Content -LiteralPath $file.FullName -Raw|ConvertFrom-Json
}
function Assert-TestVmLabRelative([string]$Path) {
 if(-not $Path -or [IO.Path]::IsPathRooted($Path) -or $Path -match '[:\x00-\x1f]' -or $Path -match '(^|[\\/])\.\.([\\/]|$)'){throw 'Lab relative member required.'}
}
function Read-TestVmLabConfiguration([string]$Path,[string]$ApprovedHash) {
 if($PSVersionTable.PSVersion.Major -ne 5 -or $PSVersionTable.PSVersion.Minor -ne 1){throw 'Use native Windows PowerShell 5.1.'}
 $c=Read-TestVmLabPinnedJson $Path $ApprovedHash
 if($c.Version -ne 1 -or $c.TaskName -cne 'NaryaLabRunner' -or $c.RunnerSid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or $c.CallerSid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or $c.RunnerSid -ceq $c.CallerSid){throw 'Dedicated lab identity/task binding required.'}
 if([IO.Path]::GetFullPath((Split-Path $Path -Parent)) -ine (Join-Path $env:ProgramData 'NaryaLabRunner')){throw 'Fixed installed configuration root required.'}
 $expectedVmIds=@('38d3b5ee-bcf9-4b2c-a596-51844545ea74','fdfccd61-8e30-4416-859d-37956b58afa0')
 if(@($c.VmIds).Count -ne 2 -or @($c.VmIds|Select-Object -Unique).Count -ne 2 -or @($c.VmIds|Where-Object {$expectedVmIds -notcontains [string]$_}).Count){throw 'Only the two exact approved lab VM IDs are permitted.'}
 foreach($id in $c.VmIds){if([guid]$id -eq [guid]::Empty){throw 'Invalid approved VM ID.'}}
 $root=Split-Path $Path -Parent;$engine=Join-Path $root 'engine';$null=Assert-TestVmLabProtectedPath $engine -Directory
 $seen=@{}
 foreach($member in $c.EngineFiles){
  Assert-TestVmLabRelative $member.Path
  if($member.Path -match '[\\/]' -or $seen.ContainsKey($member.Path)){throw 'Flat unique canonical engine files required.'};$seen[$member.Path]=$true
  $file=Assert-TestVmLabProtectedPath (Join-Path $engine $member.Path)
  if($member.SHA256 -notmatch '^[A-Fa-f0-9]{64}$' -or (Get-FileHash -LiteralPath $file.FullName).Hash -ine $member.SHA256 -or $file.Length -ne [long]$member.Length){throw 'Frozen engine changed.'}
 }
 if(-not $seen.ContainsKey('Invoke-TestVmSession.ps1') -or -not $seen.ContainsKey('Invoke-TestVmLabDispatcher.ps1') -or -not $seen.ContainsKey('TestVm.LabAdmission.ps1') -or @(Get-ChildItem $engine -Force -File).Count -ne $seen.Count){throw 'Complete fixed controller bundle required.'}
 $ids=@{}
 foreach($job in $c.Jobs){if($job.JobId -cnotmatch '^[a-z0-9][a-z0-9-]{0,47}$' -or $ids.ContainsKey($job.JobId) -or $job.SHA256 -notmatch '^[A-Fa-f0-9]{64}$'){throw 'Unique independently approved job ID required.'};$ids[$job.JobId]=$true}
 if(-not $ids.Count){throw 'No approved job.'}
 $c
}
function Resolve-TestVmLabJob($Configuration,[string]$Root,[string]$JobId) {
 if($JobId -cnotmatch '^[a-z0-9][a-z0-9-]{0,47}$'){throw 'Only an approved JobId is accepted.'}
 $matches=@($Configuration.Jobs|Where-Object {$_.JobId -ceq $JobId});if($matches.Count -ne 1){throw 'Unknown job ID.'}
 $dir=Join-Path (Join-Path $Root 'jobs') $JobId;$null=Assert-TestVmLabProtectedPath $dir -Directory
 $job=Read-TestVmLabPinnedJson (Join-Path $dir 'job.json') $matches[0].SHA256
 if($job.Version -ne 1 -or $job.JobId -cne $JobId -or $job.Route -notin @('IndependentlyPermittedSession','HostReadiness') -or -not $job.AuthorityRef -or -not $job.PolicyRouteRef -or $job.PriorDeniedCapability -isnot [bool] -or $job.PriorDeniedCapability){throw 'Independent authority and permitted route required; denied operations are excluded.'}
 if($job.Route -eq 'HostReadiness'){
  if($JobId -cne 'host-readiness' -or @($job.Files).Count -ne 0 -or @(Get-ChildItem $dir -Force).Count -ne 1){throw 'Fixed host-readiness job cannot carry executable inputs.'}
  return [pscustomobject]@{Job=$job;Plan=$null;Directory=$dir;ApprovalHash=$matches[0].SHA256}
 }
 $now=[datetime]::UtcNow
 if([datetime]::Parse($job.NotBeforeUtc).ToUniversalTime() -gt $now -or [datetime]::Parse($job.ExpiresUtc).ToUniversalTime() -le $now -or ([datetime]::Parse($job.ExpiresUtc).ToUniversalTime()-$now).TotalHours -gt 1){throw 'Finite approved job window invalid.'}
 $paths=@{}
 foreach($member in $job.Files){
  Assert-TestVmLabRelative $member.Path;$path=[IO.Path]::GetFullPath((Join-Path $dir $member.Path))
  if(-not $path.StartsWith($dir.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase) -or $paths.ContainsKey($path)){throw 'Duplicate or escaped job member.'};$paths[$path]=$true
  $file=Assert-TestVmLabProtectedPath $path
  if($member.SHA256 -notmatch '^[A-Fa-f0-9]{64}$' -or $file.Length -ne [long]$member.Length -or (Get-FileHash -LiteralPath $path).Hash -ine $member.SHA256){throw 'Actual approved job member changed.'}
 }
 if(@(Get-ChildItem $dir -Recurse -Force -File).Count -ne $paths.Count+1){throw 'Complete approved job inventory required.'}
 $planPath=Join-Path $dir 'plan.json';if(-not $paths.ContainsKey($planPath)){throw 'Pinned plan template required.'}
 $plan=Get-Content -LiteralPath $planPath -Raw|ConvertFrom-Json
 if($Configuration.VmIds -notcontains [string]([guid]$plan.VmId) -or [datetime]::Parse($plan.DeadlineUtc).ToUniversalTime() -gt [datetime]::Parse($job.ExpiresUtc).ToUniversalTime()){throw 'Exact VM allowlist and finite controller required.'}
 foreach($field in @('PreflightPath','VerifierPath','ScenarioPath','PayloadPath')){Assert-TestVmLabRelative $plan.$field}
 foreach($field in @('ContinuationProbePath','ContinuationScenarioPath')){if($plan.PSObject.Properties[$field]){Assert-TestVmLabRelative $plan.$field}}
 [pscustomobject]@{Job=$job;Plan=$plan;Directory=$dir;ApprovalHash=$matches[0].SHA256}
}
function Read-TestVmLabRequest([string]$Path) {
 $reader=$null;$stream=$null
 $file=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($file.PSIsContainer -or $file.Length -gt 256 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bounded IDs-only request required.'}
 for($ancestor=$file.Directory;$ancestor;$ancestor=$ancestor.Parent){if($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Request ancestor cannot be a reparse point.'}}
 $stream=[IO.File]::Open($file.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
 try{$reader=[IO.StreamReader]::new($stream);$buffer=New-Object char[] 257;$count=$reader.ReadBlock($buffer,0,257);if($count -gt 256){throw 'Request too large.'};$text=[string]::new($buffer,0,$count);try{$request=$text|ConvertFrom-Json -ErrorAction Stop}catch{throw 'Request JSON invalid; contents withheld.'}}finally{if($reader){$reader.Dispose()}else{$stream.Dispose()}}
 if(@($request.PSObject.Properties).Count -ne 1 -or $request.PSObject.Properties.Name -cne 'JobId' -or $request.JobId -isnot [string] -or $request.JobId -cnotmatch '^[a-z0-9][a-z0-9-]{0,47}$'){throw 'Request accepts only one literal JobId; paths/arguments refused.'}
 $request.JobId
}
function Assert-TestVmLabTerminal($Terminal) {
 if(-not $Terminal.Success -or -not $Terminal.JobClosed -or -not $Terminal.ZeroDescendants -or -not $Terminal.Canonical.CanonicalReturnSucceeded -or $Terminal.Canonical.VerificationDisposition -notin @('Verified','Reconciled')){throw 'Controller did not verify checked completion; retain ownership.'}
}
function Assert-TestVmLabTaskDefinition($Definition,[string]$Executable,[string]$Arguments,[string]$WorkingDirectory,[string]$Account) {
 if($Definition.Triggers.Count -ne 0 -or $Definition.Actions.Count -ne 1){throw 'One fixed action with no triggers is required.'}
 $action=$Definition.Actions.Item(1)
 if($action.Path -ine $Executable -or $action.Arguments -cne $Arguments -or $action.WorkingDirectory -ine $WorkingDirectory){throw 'Installed fixed action differs.'}
 $actualIdentity=[string]$Definition.Principal.UserId
 try {
  $expectedSid=if($Account -match '^S-1-'){[Security.Principal.SecurityIdentifier]::new($Account).Value}else{[Security.Principal.NTAccount]::new($Account).Translate([Security.Principal.SecurityIdentifier]).Value}
  $actualSid=if($actualIdentity -match '^S-1-'){[Security.Principal.SecurityIdentifier]::new($actualIdentity).Value}else{[Security.Principal.NTAccount]::new($actualIdentity).Translate([Security.Principal.SecurityIdentifier]).Value}
 }catch{throw 'Dedicated task identity cannot be resolved.'}
 if($actualSid -cne $expectedSid -or [int]$Definition.Principal.LogonType -ne 1 -or [int]$Definition.Principal.RunLevel -ne 1){throw 'Dedicated password-logon highest identity differs.'}
 if($Definition.Settings.ExecutionTimeLimit -cne 'PT1H' -or [int]$Definition.Settings.MultipleInstances -ne 2){throw 'Finite nonoverlapping task settings differ.'}
}
function Assert-TestVmLabTaskAcl([string]$Sddl,[string]$RunnerSid,[string]$CallerSid) {
 $descriptor=[Security.AccessControl.RawSecurityDescriptor]::new($Sddl)
 if($null -eq $descriptor.DiscretionaryAcl){throw 'Task requires an explicit DACL.'}
 $expected=@{'S-1-5-18'=0x1f01ff;'S-1-5-32-544'=0x1f01ff}
 $expected[$RunnerSid]=0x1200a9;$expected[$CallerSid]=0x1200a9
 $actual=@{}
 foreach($ace in $descriptor.DiscretionaryAcl){
  if($ace -isnot [Security.AccessControl.CommonAce] -or $ace.AceQualifier -ne [Security.AccessControl.AceQualifier]::AccessAllowed -or $ace.IsCallback -or $ace.AceFlags -ne [Security.AccessControl.AceFlags]::None){throw 'Unexpected task access entry.'}
  $sid=$ace.SecurityIdentifier.Value
  if(-not $expected.ContainsKey($sid)){throw 'Unexpected task trustee.'}
  # Scheduler expands generic file rights and may add redundant runner-read ACEs.
  $mask=[long]$ace.AccessMask -band 0xffffffffL
  if($mask -band 0x10000000L){$mask=($mask -band 0xefffffffL) -bor 0x1f01ffL}
  if($mask -band 0x80000000L){$mask=($mask -band 0x7fffffffL) -bor 0x120089L}
  if($mask -band 0x20000000L){$mask=($mask -band 0xdfffffffL) -bor 0x1200a0L}
  $actual[$sid]=([long]$actual[$sid]) -bor $mask
 }
 foreach($sid in $expected.Keys){if(-not $actual.ContainsKey($sid) -or $actual[$sid] -ne $expected[$sid]){throw 'Task effective access differs.'}}
}
function Copy-TestVmLabJob($Configuration,$Resolved,[string]$Root) {
 $workRoot=Join-Path $Root 'work';$null=Assert-TestVmSessionPrivatePath $workRoot -Directory
 $id=$Resolved.Job.JobId;$work=Join-Path (Join-Path $Root 'work') $id
 if(Test-Path -LiteralPath $work){throw 'Job already claimed; no automatic replay.'}
 New-TestVmSessionDirectory $work
 foreach($set in @(@{Base=(Join-Path $Root 'engine');Files=$Configuration.EngineFiles;Dest=(Join-Path $work 'engine')},@{Base=$Resolved.Directory;Files=$Resolved.Job.Files;Dest=(Join-Path $work 'job')})){
  New-TestVmSessionDirectory $set.Dest
  foreach($member in $set.Files){
   $target=Join-Path $set.Dest $member.Path;$parent=Split-Path $target
   if(-not(Test-Path -LiteralPath $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
   $source=Join-Path $set.Base $member.Path;$null=Assert-TestVmLabProtectedPath $source
   if((Get-FileHash -LiteralPath $source).Hash -ine $member.SHA256){throw 'Approval changed before copy.'}
   [IO.File]::Copy($source,$target,$false);Protect-TestVmSessionFile $target
   if((Get-Item $target).Length -ne [long]$member.Length -or (Get-FileHash -LiteralPath $target).Hash -ine $member.SHA256){throw 'Private exact copy failed readback.'}
  }
 }
 $plan=Get-Content (Join-Path $work 'job\plan.json') -Raw|ConvertFrom-Json
 foreach($field in @('PreflightPath','VerifierPath','ScenarioPath','PayloadPath','ContinuationProbePath','ContinuationScenarioPath')){if($plan.PSObject.Properties[$field]){$plan.$field=Join-Path (Join-Path $work 'job') $plan.$field}}
 $plan.ArtifactsPath=Join-Path $work 'artifacts'
 $plan|Add-Member -MemberType NoteProperty -Name CredentialPath -Value (Join-Path $Root "credentials\$env:COMPUTERNAME-$($plan.VmId).bin") -Force
 # Replace only the declared installation-specific source map. Each copied source
 # is still bound to its administrator-approved raw bytes in EngineFiles.
 $pins=[ordered]@{}
 foreach($member in $Configuration.EngineFiles){$pins[$member.Path]=$member.SHA256}
 $plan.SourcePins=[pscustomobject]$pins
 $planPath=Join-Path $work 'session.json';Write-TestVmSessionJson $planPath $plan
 [pscustomobject]@{PlanPath=$planPath;PlanHash=(Get-FileHash $planPath).Hash;Entry=(Join-Path $work 'engine\Invoke-TestVmSession.ps1');Work=$work}
}
