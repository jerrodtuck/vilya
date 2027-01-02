# Local disposable state and fake transport only.
$ErrorActionPreference='Stop'
. "$PSScriptRoot\TestVm.Runner.ps1"
$root=Join-Path $env:TEMP ('vilya-lease-'+[guid]::NewGuid().ToString('N'))
function Get-TestVmStateRoot {$root}
. "$PSScriptRoot\Test-Fixture.LabSettings.ps1"
Use-TestVmFixtureAppData $root
function Get-TestVmFreeSpace($VmId){[pscustomobject]@{Volume='C:\';FreeBytes=[long]1TB}} # #424 gate: fake measurement, ample space
function Assert($condition,$message){if(-not $condition){throw $message}}
function Denied([scriptblock]$action){$denied=$false;try{& $action|Out-Null}catch{$denied=$true};Assert $denied 'Expected denial'}
$id=[guid]::NewGuid();$baseline=[guid]::NewGuid();$script:calls=@();$script:fail=''
function Invoke-TestVmOperationLocked($Action,$Context,$TimeoutSeconds){$script:calls+=$Action;if($Action -eq $script:fail){throw 'fixture failure'}}
try {
 $grant=New-TestVmReservation $id $baseline fixture/repo 402 fixture fixture ([datetime]::UtcNow.AddHours(1))
 $path=$grant.ReservationPath
 Assert ((Get-TestVmReservation $id).state -eq 'Reserved') 'Grant persists across commands'
 Assert (-not ((Get-TestVmReservation $id).PSObject.Properties.Name -contains 'token')) 'Status excludes token'
 Denied {New-TestVmReservation $id $baseline other/repo 402 other other ([datetime]::UtcNow.AddHours(1))}
 Denied {Assert-TestVmGrant $id $path wrong $grant.Generation $baseline}
 Denied {Assert-TestVmGrant $id $path $grant.Token ($grant.Generation+1) $baseline}
 Denied {& "$PSScriptRoot\Reset-TestVm.ps1"}
 $context=@{VmId=$id;CheckpointId=$baseline;ArtifactsPath=(Join-Path $root 'evidence')}
 Complete-TestVmReservation $id $baseline $path $grant.Token $grant.Generation $context {param($c) $true}
 Assert (($script:calls -join ',') -eq 'DisconnectNetwork,Export,Restore,DisconnectNetwork,Ready') 'Verified return order'
 Assert ((Get-TestVmReservation $id).state -eq 'Available') 'Verified release'
 $next=New-TestVmReservation $id $baseline fixture/repo 402 fixture next ([datetime]::UtcNow.AddHours(1))
 Assert ($next.Generation -gt $grant.Generation) 'Generation increments'
 Denied {Assert-TestVmGrant $id $path $grant.Token $grant.Generation $baseline}
 $script:calls=@();$script:fail='Export'
 Denied {Complete-TestVmReservation $id $baseline $path $next.Token $next.Generation $context {$true}}
 Assert (($script:calls -join ',') -eq 'DisconnectNetwork,Export') 'Failed export prevents restore'
 Assert ((Get-TestVmReservation $id).state -eq 'Blocked') 'Failed return retains owner'
 Denied {New-TestVmReservation $id $baseline fixture/repo 402 fixture third ([datetime]::UtcNow.AddHours(1))}
 Assert ((Reconcile-TestVmReservation $id).state -eq 'Blocked') 'No automatic takeover'
 # A separate process cannot enter a currently held transition mutex.
 $m=Enter-TestVmLock $id
 try {
  $runner=Join-Path $PSScriptRoot 'TestVm.Runner.ps1'
  $command='. ''{0}'';try{{$childLock=Enter-TestVmLock ''{1}'';$childLock.ReleaseMutex();$childLock.Dispose();exit 2}}catch{{exit 0}}' -f $runner,$id
  & powershell.exe -NoProfile -NonInteractive -Command $command
  Assert ($LASTEXITCODE -eq 0) 'Competing process exclusion'
 } finally {$m.ReleaseMutex();$m.Dispose()}
 # A different disposable slot proves false verifier and expiry independently.
 $other=[guid]::NewGuid()
 $g=New-TestVmReservation $other $baseline fixture/repo 402 fixture falsecheck ([datetime]::UtcNow.AddHours(1))
 $context.VmId=$other;$script:fail=''
 Denied {Complete-TestVmReservation $other $baseline $g.ReservationPath $g.Token $g.Generation $context {$false}}
 Assert ((Get-TestVmReservation $other).state -eq 'Blocked') 'False baseline verifier retains block'
 $v=Read-TestVmLease $g.ReservationPath;$v.expires_utc=[datetime]::UtcNow.AddSeconds(-1).ToString('o');Write-TestVmLease $g.ReservationPath $v
 Denied {Assert-TestVmGrant $other $g.ReservationPath $g.Token $g.Generation $baseline}
 Denied {New-TestVmReservation $other $baseline fixture/repo 402 fixture expired ([datetime]::UtcNow.AddHours(1))}
 $abandonedId=[guid]::NewGuid()
 $handle=[Threading.Mutex]::new($false,"Global\NaryaTestVm-$abandonedId")
 try {
  $command='. ''{0}'';$childLock=Enter-TestVmLock ''{1}'';[Environment]::Exit(0)' -f $runner,$abandonedId
  & powershell.exe -NoProfile -NonInteractive -Command $command
  Assert ($LASTEXITCODE -eq 0) 'Abandon fixture completed'
  Denied {Enter-TestVmLock $abandonedId}
 } finally {$handle.Dispose()}
 $script:prompted=$false
 function Get-Credential {$script:prompted=$true;throw 'Unexpected prompt'}
 Denied {Get-TestVmCredentialFile (Join-Path $root 'missing.bin') lab-admin $id}
 Assert (-not $script:prompted) 'Normal read never enrolls'
 $credentialPath=Join-Path $root 'private/fixture.bin'
 $credential=[pscredential]::new('lab-admin',(ConvertTo-SecureString 'fixture-only' -AsPlainText -Force))
 Save-TestVmCredentialFile $credentialPath $credential $id
 $loaded=Get-TestVmCredentialFile $credentialPath lab-admin $id
 Assert ($loaded.UserName -eq 'lab-admin') 'DPAPI reads under current runner identity'
 Denied {Get-TestVmCredentialFile $credentialPath lab-admin ([guid]::NewGuid())}
 $timeoutId=[guid]::NewGuid()
 $timeoutGrant=New-TestVmReservation $timeoutId $baseline fixture/repo 402 fixture timeout ([datetime]::UtcNow.AddHours(1))
 $context.VmId=$timeoutId
 $timer=[Diagnostics.Stopwatch]::StartNew()
 Denied {Complete-TestVmReservation $timeoutId $baseline $timeoutGrant.ReservationPath $timeoutGrant.Token $timeoutGrant.Generation $context {Start-Sleep -Seconds 20;$true} 1}
 Assert ($timer.Elapsed.TotalSeconds -lt 10 -and (Get-TestVmReservation $timeoutId).state -eq 'Blocked') 'Bounded verifier timeout retains owner'
 # #427: Complete refuses a too-long context artifacts path before the lock, the lease write and any transport call.
 # The message gives the measured length and the limit, and never the path. A device prefix and 300 characters get the same refusal.
 $limit=Get-TestVmArtifactsPathLimit Context
 Assert ($root.Length -lt $limit-1) "The test base folder has $($root.Length) characters; the path-limit cases need fewer than $($limit-1)."
 $atLimit=Join-Path $root ('p'*($limit-$root.Length-1));$overLimit=$atLimit+'p'
 $pathId=[guid]::NewGuid();$pathGrant=New-TestVmReservation $pathId $baseline fixture/repo 427 fixture pathlimit ([datetime]::UtcNow.AddHours(1))
 $pathLeaseHash=(Get-FileHash $pathGrant.ReservationPath).Hash
 foreach($refused in @(@{Path=$overLimit;Length=$limit+1},@{Path=('\\?\'+$atLimit);Length=$limit+4},@{Path=('C:\'+('p'*297));Length=300})){
  $script:calls=@();$script:fail='';$message=''
  try{Complete-TestVmReservation $pathId $baseline $pathGrant.ReservationPath $pathGrant.Token $pathGrant.Generation @{VmId=$pathId;CheckpointId=$baseline;ArtifactsPath=$refused.Path} {param($c) $true}}catch{$message=$_.Exception.Message}
  Assert ($message -match "^Artifacts path refused: .*\blength $($refused.Length)\b.*\blimit $limit for a context artifacts path\b") "A path of $($refused.Length) characters gets the path refusal with the length and the limit; observed '$message'"
  Assert ($message -notmatch 'ppp' -and $message -notmatch [regex]::Escape($root)) 'The path refusal never gives the path'
  Assert ((Get-FileHash $pathGrant.ReservationPath).Hash -eq $pathLeaseHash -and (Get-TestVmReservation $pathId).state -eq 'Reserved' -and $script:calls.Count -eq 0) 'A refused path leaves the lease unchanged and makes no transport call'
 }
 Complete-TestVmReservation $pathId $baseline $pathGrant.ReservationPath $pathGrant.Token $pathGrant.Generation @{VmId=$pathId;CheckpointId=$baseline;ArtifactsPath=$atLimit} {param($c) $true}
 Assert ($atLimit.Length -eq $limit -and (Get-TestVmReservation $pathId).state -eq 'Available') 'A path of exactly the limit is accepted, and the same grant returns after a refusal'
 . "$PSScriptRoot\TestVm.Transport.ps1"
 Denied {Invoke-TestVmOperation Restore $context 1}
 Write-Host 'PASS durable lifecycle, competing grant, token/generation, legacy guard, failed-return retention and artifacts path limit'
} finally {
 $resolved=[IO.Path]::GetFullPath($root);$temp=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')+'\'
 if($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolved -Leaf) -like 'vilya-lease-*' -and (Test-Path -LiteralPath $resolved)){Remove-Item -LiteralPath $resolved -Recurse -Force}
}
