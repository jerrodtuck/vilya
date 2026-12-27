# Early refusal of an artifacts path that cannot hold the engine's own evidence names (#427).
# Each entry calls the check before a lock, a lease write or a VM action. The check reads no file and changes nothing.
Set-StrictMode -Version Latest

# Windows accepts a plain file path of 259 characters at most. The limits are fixed.
# They do not change with the LongPathsEnabled host setting, so plain tools can open the evidence on each host.
# Context (148): the longest engine-made name below a context artifacts path is the temporary copy that
#   Export-TestVmPreStagingEvidence writes, with a 32-character hexadecimal GUID in each name.
# Session (138): for an unstarted return, a session passes <plan artifacts>\preflight as the context.
# A longer engine-made name needs a lower limit. The boundary tests fail when a name grows.
function Get-TestVmArtifactsPathLimit([ValidateSet('Context','Session')][string]$Kind) {
 $context=259-('\prestage-return-'.Length+32+'\prestage-source-'.Length+32+'.evidence.tmp'.Length)
 if($Kind -eq 'Session'){$context-'\preflight'.Length}else{$context}
}

# The messages give the measured length and the limit. They never give the path.
function Assert-TestVmArtifactsPath([string]$Path,[ValidateSet('Context','Session')][string]$Kind) {
 $limit=Get-TestVmArtifactsPathLimit $Kind
 $kindName=$Kind.ToLowerInvariant()
 $advice="limit $limit for a $kindName artifacts path. Use a short private root."
 if([string]::IsNullOrWhiteSpace($Path)){throw "Artifacts path refused: the path is empty; $advice"}
 # A device prefix turns the Windows length rule off, so a length check cannot protect the evidence.
 if($Path.StartsWith('\\?\') -or $Path.StartsWith('\\.\')){throw "Artifacts path refused: a \\?\ or \\.\ prefix is not accepted (length $($Path.Length)); $advice"}
 $full=$null
 try {$full=[IO.Path]::GetFullPath($Path)}
 catch {
  if($_.Exception.GetBaseException() -is [IO.PathTooLongException]){throw "Artifacts path refused: length $($Path.Length) is more than the $advice"}
  throw "Artifacts path refused: the path is not a valid Windows path (length $($Path.Length)); $advice"
 }
 $length=$full.TrimEnd('\').Length
 if($length -gt $limit){throw "Artifacts path refused: length $length is more than the $advice"}
}
