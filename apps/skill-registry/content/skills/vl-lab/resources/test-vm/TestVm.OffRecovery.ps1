# Evidence-only boot is an explicit trusted recovery action, never inferred from Off.
function Get-TestVmOffReturnDescriptor($Record,$Lease,[hashtable]$Context,[int]$TimeoutSeconds,[datetime]$ExpiresUtc,[datetime]$HolderBoundary) {
 if($Record.guest_state -cne 'Off' -or $Record.boot_purpose -cne 'RetrieveExistingEvidenceOnly' -or $Record.boot_authority_ref -cne $Record.authority_ref){throw 'Explicit evidence-only boot authority required.'}
 if($Record.guest_root -cne $Context.GuestRoot -or $Context.GuestRoot -cnotmatch '^C:\\ProgramData\\NaryaTestRuns\\[a-f0-9]{32}$'){throw 'Genuine existing GuestRoot required.'}
 $journal=Get-Content -LiteralPath (Join-Path (Get-TestVmStateRoot) "$($Lease.vm_id).json") -Raw|ConvertFrom-Json
 if($journal.State -cne 'Dirty' -or $journal.RunId -cne (Split-Path $Context.GuestRoot -Leaf) -or $journal.CheckpointId -ne $Lease.baseline_checkpoint_id -or [IO.Path]::GetFullPath($journal.Artifacts) -ine [IO.Path]::GetFullPath($Context.ArtifactsPath)){throw 'Original dirty run binding mismatch.'}
 $safety=Read-TestVmProtectedEvidence $Record.startup_safety_path $Record.startup_safety_hash
 $proof=[Text.Encoding]::UTF8.GetString($safety.Bytes).TrimStart([char]0xFEFF)|ConvertFrom-Json
 if($proof.host_id -cne $Lease.host_id -or $proof.vm_id -ne $Lease.vm_id -or $proof.baseline_checkpoint_id -ne $Lease.baseline_checkpoint_id -or $proof.generation -ne $Lease.generation -or $proof.run -cne $Lease.run -or $proof.guest_root -cne $Context.GuestRoot -or $proof.authority_ref -cne $Record.authority_ref -or $proof.disposition -cne 'ApprovedEvidenceRetrievalOnly' -or -not $proof.observations_ref){throw 'Trusted startup-safety evidence binding missing.'}
 foreach($field in @('no_interactive_logon','no_boot_triggered_task_replay','no_scenario_execution')){if($proof.$field -isnot [bool] -or $proof.$field -ne $true){throw 'Startup safety unknown or incompatible.'}}
 if([datetime]::Parse($proof.observed_utc).ToUniversalTime() -gt [datetime]::UtcNow -or [datetime]::Parse($proof.observed_utc).ToUniversalTime() -lt $HolderBoundary){throw 'Startup observations stale or invalid.'}
 # A caller-approved enclosing supervisor must include all seven waits and overhead.
 $outer=[long]$Record.outer_timeout_seconds
 if($outer -le (7L*$TimeoutSeconds) -or $outer -ge 3600 -or $ExpiresUtc.ToUniversalTime() -lt [datetime]::UtcNow.AddSeconds($outer)){throw 'Explicit outer/lease budget cannot enclose evidence-only return.'}
 [pscustomobject]@{GuestRoot=$Context.GuestRoot;StartupSafetyPath=$safety.Path;StartupSafetyHash=$safety.Hash;AuthorityRef=$Record.authority_ref;OuterTimeoutSeconds=$outer}
}
