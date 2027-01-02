# Lab runbook

How to test something on a shared lab VM and roll the VM back. The worked example is an installer.

A slot is one lab VM with a baseline checkpoint. The baseline checkpoint is the clean state. A rollback returns the VM to it.

The lab settings give the slot numbers, and the VM name and the baseline checkpoint of each slot. The read-only check of a slot prints them. See the section "Lab settings".

## Quick manual test (operator only)

Use this route to try something by hand. An agent never uses it.

1. Run the read-only check in the section "Check a slot". Continue only if it passes.
2. Tell the orchestrator which slot you use. It then asks for no lab run on that slot.
3. Open Hyper-V Manager.
4. Find the VM that the check names. If it is `Off`, start it.
5. Connect to the VM and log in.
6. Test by hand. For example, run your installer.
7. To roll back, right-click the baseline checkpoint that the slot settings name and select **Apply**. Do not select **Take Checkpoint and Apply**.
8. If the VM is not `Running` after Apply, start it.
9. Leave the VM running.
10. Tell the orchestrator that the slot is free again.

Rules for this route:

- Do not create a checkpoint. If you created one, delete it after the rollback.
- Do not edit a lease file.
- Finish within about 55 minutes of the VM start. A guest with a Windows evaluation image shuts itself down about 60 minutes after it boots.

The lease does not show a manual test. It stays `Available`, so a lab run can reserve the slot while you test. That is why step 2 is necessary.

Apply runs no check of the result. For a checked rollback, run the operator reset in the section "A stuck slot". The next scripted run also restores the baseline before its scenario starts.

## Before a command

Run each command of this page from the main clone of the repository that the run is for. A run puts its files in `local\lab` of that clone.

Set the engine folder and the slot, and go to the main clone, once in each Windows PowerShell window:

```powershell
$lab = "$HOME\.claude\skills\vl-lab\resources\test-vm"
```

```powershell
$slot = "<slot number>"
```

For a run, set also the repository and the issue that the lease records. Use `manual` when there is no issue.

```powershell
$repo = "<owner/repository>"
```

```powershell
$issue = "<issue number>"
```

```powershell
Set-Location "<main clone of your repository>"
```

To test an engine change of an open PR, set `$lab` to the `skills\vl-lab\resources\test-vm` folder of the PR checkout. Stay in the main clone.

## Lab settings

The lab values are in one file on the lab computer, not in the repository:

```text
%LOCALAPPDATA%\Vilya\Lab\lab-slots.json
```

The engine README, section [Settings of your lab](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-lab/resources/test-vm/README.md#settings-of-your-lab), says how to make the file. Only the operator changes it, or a lab session in a turn where the operator is present and named the change.

The slot check must pass before a run. It changes no VM and no lease. Run it after each change of the file, and one time after an engine update that changes the check, as a member of Hyper-V Administrators, or in an elevated window:

```powershell
powershell -NoProfile -File "$lab\Test-TestVmLabSlots.ps1"
```

When each slot passes, it writes a record next to the file. A run and an operator reset refuse a file that has no such record. Each checkout on this computer reads the same file and the same record, so a check from the installed engine also counts for the engine of a PR checkout.

## Check a slot (read-only)

This check changes nothing and asks for no elevation.

Run the check:

```powershell
powershell -NoProfile -File "$lab\Invoke-LabTest.ps1" -Slot $slot -CheckOnly
```

It prints the VM name, the lease state and generation, the VM state, the name of the baseline checkpoint, whether the current checkpoint is the baseline, the checkpoint list, and the free space with its minimum. It also fails for a network adapter that is connected to a switch, on the VM or in the baseline checkpoint. For the VM, the operator sets the adapter to `Not connected` in the VM settings in Hyper-V Manager. A baseline checkpoint with a connected adapter needs a new baseline, which only the operator provisions; a reset does not repair it, because it restores that baseline. It ends with `Start check passed` (exit code 0) or with a list of problems (exit code 1).

If it reports that it cannot read the VM or the lease, run the same command as a member of Hyper-V Administrators or in an elevated window. It still changes nothing.

If it reports that a run is in progress, another process holds the VM. Check again after that run ends. A check during a run fails with exit code 1, and it can also report that the current checkpoint and disk are not the baseline.

## Test an installer and roll back

`Invoke-LabTest.ps1` does one complete run with one command. It reserves the slot, makes a run checkpoint, starts the VM, runs your scenario and exports the results. Then it restores the baseline, verifies it and releases the slot.

1. Make a payload folder in the main clone, for example `local\lab\payload`.
2. Put exactly one `.msi` or `.exe` file in it.
3. Put the installer's silent switches on one line in `args.txt` in the same folder. The switches depend on the installer type. If they are wrong, the installer opens a window in the guest and waits for a click that never comes. Common switches:

   | Installer type | Silent switches |
   | --- | --- |
   | Inno Setup | `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART` |
   | NSIS | `/S` |
   | MSI | `/qn` |

   Without `args.txt`, the scenario uses `/qn` for an `.msi` file. For an `.exe` file it looks for an Inno Setup or NSIS marker in the file and uses that type's switches. For any other `.exe` file it uses `/quiet`. `result.json` records the type it found and the switches it used.
4. Run the check in the section above. Continue only if it passes.
5. In a Windows PowerShell window (elevation is not necessary), run:

```powershell
powershell -NoProfile -File "$lab\Invoke-LabTest.ps1" -Slot $slot -ScenarioPath "$lab\examples\installer\scenario.ps1" -PayloadPath "local\lab\payload" -OwnerRepo $repo -Issue $issue
```

6. If your account is in Hyper-V Administrators, the run stays in this window and there is no UAC prompt. An Administrator who is not in that group gets a UAC prompt: approve it, and a second window opens with elevation and does the run. The script refuses each other account.
7. Do not click inside the window that does the run. A click can pause it.
8. When an elevated window shows `Press Enter to close this window`, press Enter.

The window that you started then shows the outcome, the exit code and the evidence folder.

The example scenario is `examples\installer\scenario.ps1` in the engine folder. It runs the installer silently, writes its results and exits with the installer's exit code. To test something else, write a scenario with the same three parameters: `-PayloadPath`, `-ResultsPath` and `-SecretsPath`.

Options:

- `-Slot` selects the slot. It is required. The lab settings give the numbers.
- `-ScenarioTimeoutSeconds` is the time limit for the scenario. The default is 1800. The script refuses more than 3000, because a guest with an evaluation image shuts down about 60 minutes after boot.
- `-Issue` puts an issue number in the lease. The default is `manual`.
- `-OwnerRepo` puts the repository in the lease. The default is `jerrodtuck/vilya`.
- `-ArtifactsRoot` puts the run folders somewhere else. Without it, they go in `local\lab` of the main clone.

## Read the results

Each run has its own folder, `local\lab\<slot>-<UTC time>` in the main clone. Both windows print its path.

The script finds the main clone with git, from the folder that you run it in. From a worktree or a PR checkout, it still uses the main clone. The optional row `Local folder` of the Repo config can give another name than `local`. Outside a repository the run stops before it changes anything.

| File | What it holds |
| --- | --- |
| `summary.json` | The outcome, the stage where a run stopped, the scenario exit code and the final lease state |
| `stages.jsonl` | One line for each stage of the run |
| `transcript.txt` | The text of the window that did the run |
| `artifacts\results\result.json` | The installer name, the installer type, the switches used and where they came from, and the exit code |
| `artifacts\results\installed-programs.json` | The programs installed in the guest after the installer ran |
| `artifacts\results\install.log` | The installer log, for an `.msi` file only |
| `artifacts\baseline-verification-<UTC>.json` | Each check of the restored baseline |

| Exit code | Meaning |
| --- | --- |
| 0 | The scenario passed. The slot is back on its baseline and `Available`. |
| 2 | The scenario failed. The slot is still back on its baseline and `Available`. |
| 1 | The run stopped, or the engine failed before the scenario gave an exit code. Read `summary.json` and the lease state that the window printed. |

The one-command run uses no network and has no network option. The return disconnects each network adapter, and the standard verifier checks that none is connected (`NetworkDisconnected`). For a networked run, see [Networked run](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-lab/resources/test-vm/README.md#networked-run) in the engine README.

How the rollback works: after the export, the return restores the baseline checkpoint, starts the VM and runs the standard verifier. Then it deletes the run checkpoint and verifies again. Only then is the slot `Available`. The changes from the test, such as the installed program, are gone from the guest.

A rollback restores only the guest. It does not undo writes outside the guest, for example to a database or a service.

## Agent runs

A worker and the orchestrator start no lab run. A worker prepares the change and asks for the run on the owning issue. The operator opens a separate session in the main clone, and that lab session does the run. It follows the [lab session rule](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-lab/references/lab-session.md). That rule also has the text that starts the session.

Rules for each agent:

- An agent never uses the quick manual test.
- A lab session runs a cycle only through an authorized host route: a member of Hyper-V Administrators, or an elevated session. Without that route, it stops before the reservation.
- An agent does not add a privileged service and does not change UAC policy.
- An agent never edits or releases a lease file by hand.
- An agent never prints, pastes or logs the reservation token. Status and board output do not show it.
- An agent never runs `Reset-LabSlot.ps1` and never puts it in a brief.
- An agent uses no force and no automatic retry. A failed return stays `Blocked` until the operator acts.
- An uncertain holder or an expired grant never gives an agent the slot.
- If a grant fails and the status shows `last_operator_reset` with the agent's own generation, the agent stops and reports. It starts no recovery work.

A lab run uses these exact values:

- the host and the VM ID;
- the approved baseline checkpoint;
- the owner repo, the issue, the session and the run;
- the UTC expiry of the reservation;
- the approved scenario and the artifacts path.

A friendly VM name or a board column is not enough to identify a slot.

## A stuck slot

A slot is stuck when its lease is `Blocked`, when it stays `Reserved` after a broken run, or when it holds leftover checkpoints below its baseline.

The fix is the operator reset. Only the operator runs it, at an interactive elevated Windows PowerShell console (`powershell.exe`, not ISE):

```powershell
& "$lab\Reset-LabSlot.ps1" -Slot $slot
```

A new slot has no lease file yet, so the check of that slot cannot read its lease. Run the operator reset on it one time first.

The reset refuses a settings file that did not pass the slot check. Run the check in the section "Lab settings" first.

Add `-Force` only for an unexpired `Reserved` lease or an unreadable lease file. `-Force` does not override a live process that holds the VM lock.

The reset restores the baseline, deletes the checkpoints below it, starts the VM and runs the standard verifier. If each step passes, the lease is `Available` with a new generation. If a step fails, the lease stays `Blocked`. Run the command again.

The reset discards guest results that no one exported. If those results are important, use a checked-return recovery mode from the engine README before the reset.

The reset writes its log to `%LOCALAPPDATA%\Vilya\Lab\resets\<slot>-<UTC time>`.

## Remote route

A lab session on a different computer of the operator can run a cycle through SSH. No person is at the lab computer.
The account is `vilya-lab`: a local standard account in Hyper-V Administrators, not in Administrators.
Logon is by public key only, on the private network only. No agent session, AI login or GitHub login exists under the account.

The rules of the section "Agent runs" apply. Only the operator makes a host change.

The account shares the lease folder and the VM locks with the operator. Each member of Hyper-V Administrators on a lab computer can read and write each lease, and thus can read its token. No worker reads, copies or prints a lease token.

In the commands, replace each value in `< >`. Do not put a computer name, an address or an ID in an issue or in Git.

### Before the visit: the key, on the client computer (operator only)

In an elevated Windows PowerShell:

```powershell
Set-Service ssh-agent -StartupType Automatic; Start-Service ssh-agent
```

In a normal window:

```powershell
ssh-keygen -t ed25519 -f "$HOME\.ssh\vilya-lab"
```

```powershell
ssh-add "$HOME\.ssh\vilya-lab"
```

```powershell
Get-Content "$HOME\.ssh\vilya-lab.pub"
```

Keep that public key line for step 7. A public key is not a secret. Then delete the private key file. The agent keeps the key. If the agent loses it, make a new key.

```powershell
Remove-Item "$HOME\.ssh\vilya-lab"
```

### The visit, on the lab computer (operator only)

Do each step in one elevated Windows PowerShell window, except where a step names a different window. If a step fails, stop and report the step number on the issue.

**1. Update the skills and write one lease.** Update the Vilya skills. Then run one lab cycle, or one reserve and return, as usual. Read the rights of the lease folder:

```powershell
(Get-Acl "$env:ProgramData\NaryaTestVm").GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]) | Format-Table IdentityReference,FileSystemRights
```

Check (R1): four entries. They are your account, `S-1-5-18` and `S-1-5-32-544` with `FullControl`, and `S-1-5-32-578` with `Modify, Synchronize`.

**2. Create the account.** The password is necessary for step 6 only. Do not store it.

```powershell
Add-Type -AssemblyName System.Web; $password = [Web.Security.Membership]::GeneratePassword(32, 6); New-LocalUser -Name vilya-lab -Password (ConvertTo-SecureString $password -AsPlainText -Force) -PasswordNeverExpires; $password
```

Check: `Get-LocalUser vilya-lab` shows `Enabled` as `True`.

**3. Add the account to Hyper-V Administrators only.**

```powershell
Add-LocalGroupMember -SID S-1-5-32-578 -Member vilya-lab
```

Check: the first list names `vilya-lab`, and the second list does not.

```powershell
Get-LocalGroupMember -SID S-1-5-32-578
```

```powershell
Get-LocalGroupMember -SID S-1-5-32-544
```

**4. Install the OpenSSH server.** The install adds a firewall rule for each network. Disable that rule before the first start. The first start writes the default settings file.

```powershell
Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
```

```powershell
Disable-NetFirewallRule -Name OpenSSH-Server-In-TCP
```

```powershell
Set-Service sshd -StartupType Automatic; Start-Service sshd
```

Check: `Get-Service sshd` shows `Running`.

**5. Set the server settings.** Public-key logon only, one account, the private network only. The new lines go at the top, because the first value of a setting counts.

```powershell
$address = "<address of the lab computer on the private network>"
```

```powershell
$network = "<address range of the private network>"
```

```powershell
$config = "$env:ProgramData\ssh\sshd_config"; Set-Content $config -Encoding ascii -Value (@('PubkeyAuthentication yes', 'PasswordAuthentication no', 'KbdInteractiveAuthentication no', 'AllowUsers vilya-lab', "ListenAddress $address") + (Get-Content $config))
```

```powershell
New-NetFirewallRule -Name Vilya-Lab-SSH -DisplayName 'Vilya lab SSH' -Direction Inbound -Protocol TCP -LocalPort 22 -LocalAddress $address -RemoteAddress $network -Action Allow
```

```powershell
Restart-Service sshd
```

Check: the four settings and the address, then the rule.

```powershell
& "$env:WINDIR\System32\OpenSSH\sshd.exe" -T | Select-String '^(pubkeyauthentication|passwordauthentication|kbdinteractiveauthentication|allowusers|listenaddress) '
```

```powershell
Get-NetFirewallRule -Name Vilya-Lab-SSH, OpenSSH-Server-In-TCP | Format-Table Name,Enabled
```

Also record the fingerprint of the server key. The first connection from the client computer must show the same value.

```powershell
ssh-keygen -lf "$env:ProgramData\ssh\ssh_host_ed25519_key.pub"
```

**6. Open a window as the account.** Enter the password of step 2. This makes the profile.

```powershell
runas /user:vilya-lab powershell.exe
```

Check, in the new window: `$env:USERPROFILE` ends with `vilya-lab`. Let scripts run for this account:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force
```

**7. Put the public key in the account.** In the window of the account:

```powershell
New-Item -ItemType Directory -Force "$HOME\.ssh" | Out-Null; Set-Content "$HOME\.ssh\authorized_keys" -Encoding ascii -Value "<public key line of the client computer>"
```

```powershell
icacls "$HOME\.ssh\authorized_keys" /inheritance:r /grant "$($env:USERNAME):F" /grant "*S-1-5-18:F"
```

Check: `icacls "$HOME\.ssh\authorized_keys"` names the account and SYSTEM only.

**8. Copy the engine and the settings file, then run the slot check.** In the elevated window:

```powershell
$account = "$env:SystemDrive\Users\vilya-lab\AppData\Local\Vilya"; New-Item -ItemType Directory -Force "$account\Lab", "$account\LabEngine" | Out-Null; Copy-Item "$env:LOCALAPPDATA\Vilya\Lab\lab-slots.json" "$account\Lab"; Copy-Item -Recurse "$HOME\.claude\skills\vl-lab\resources\test-vm" "$account\LabEngine\visit"
```

In the window of the account:

```powershell
$engine = "$env:LOCALAPPDATA\Vilya\LabEngine\visit"; powershell -NoProfile -File "$engine\Test-TestVmLabSlots.ps1"
```

Check: each slot passes, and the check writes its record.

There are now two copies of the settings file. A later change of a slot goes in both, and then each account runs the slot check.

**9. Enroll the guest credential of each VM.** Each prompt asks for the guest password. In the window of the account:

```powershell
. "$engine\TestVm.Common.ps1"; . "$engine\TestVm.Credential.ps1"; $settings = Get-Content "$env:LOCALAPPDATA\Vilya\Lab\lab-slots.json" -Raw | ConvertFrom-Json; foreach ($slot in $settings.slots) { $null = Register-TestVmCredential -Path "$env:LOCALAPPDATA\Vilya\Lab\credentials\$env:COMPUTERNAME-$($slot.vm_id).bin" -ExpectedUserName $settings.guest_user -VmId $slot.vm_id }
```

Check: one login to one guest passes. The VM must be `Running`.

```powershell
$slot = $settings.slots[0]; Invoke-Command -VMId $slot.vm_id -Credential (Get-TestVmCredentialFile "$env:LOCALAPPDATA\Vilya\Lab\credentials\$env:COMPUTERNAME-$($slot.vm_id).bin" $settings.guest_user $slot.vm_id) -ScriptBlock { 'guest login passed' }
```

**Probe line P8, while the two windows are open.** In a normal window of your account, take the lock of a VM ID that no VM has:

```powershell
. "$HOME\.claude\skills\vl-lab\resources\test-vm\TestVm.Runner.ps1"; $lock = Enter-TestVmLock '00000000-0000-4000-8000-0000000000ff'
```

In the window of the account:

```powershell
. "$engine\TestVm.Runner.ps1"; Enter-TestVmLock '00000000-0000-4000-8000-0000000000ff'
```

Pass: `VM is reserved by another process`. Fail: an `access denied` error. Then release the lock in your window:

```powershell
$lock.ReleaseMutex(); $lock.Dispose()
```

**Probe line P11, first part.** In the same window of your account, write a lease with no token in a separate probe folder:

```powershell
Write-TestVmLease "$env:ProgramData\VilyaLabProbe\probe.lease.json" @{ version = 1; host_id = $env:COMPUTERNAME; generation = 1; state = 'Available' }
```

**10. Close the window of the account.** Remove the password from the elevated window:

```powershell
Remove-Variable password
```

### Copy the engine to the lab computer

The client computer copies its own engine folder at a commit that it names. The account needs no Git and no internet.
In the main clone of Vilya on the client computer, with no local change in the engine folder:

```powershell
$labHost = "<address of the lab computer>"
```

```powershell
$commit = git rev-parse HEAD; $source = "skills\vl-lab\resources\test-vm"; git status --porcelain $source
```

Copy to a new folder for each commit. Do not copy to a folder that exists.

```powershell
scp -r $source "vilya-lab@${labHost}:AppData/Local/Vilya/LabEngine/$commit"
```

Compare the two sides. The command prints nothing when the file lists are equal.

```powershell
$root = (Resolve-Path $source).Path; $here = Get-ChildItem $root -Recurse -File | ForEach-Object { "$((Get-FileHash $_.FullName).Hash) $($_.FullName.Substring($root.Length + 1))" }
```

```powershell
$there = "`$root = `"`$env:LOCALAPPDATA\Vilya\LabEngine\$commit`"; Get-ChildItem `$root -Recurse -File | ForEach-Object { `"`$((Get-FileHash `$_.FullName).Hash) `$(`$_.FullName.Substring(`$root.Length + 1))`" }" | ssh "vilya-lab@$labHost" powershell -NoProfile -Command -
```

```powershell
Compare-Object $here $there
```

### The probe

Run the probe from the client computer before a real cycle. It starts no VM and uses no lease token. Report each line as pass or fail, with the exact error of each failure.

A line with a command in the column runs on the lab computer. Send it through SSH in this form, where `$engine` is the engine folder of the commit:

```powershell
'$engine = "$env:LOCALAPPDATA\Vilya\LabEngine\<commit>"; <command of the line>' | ssh "vilya-lab@$labHost" powershell -NoProfile -Command -
```

| # | Command | Pass means |
| --- | --- | --- |
| P0 | From the client: `ssh "vilya-lab@$labHost" whoami`; the same with `-o PubkeyAuthentication=no`; the same for a different account (one attempt each) | The first succeeds. The two others are refused. |
| P1 | `whoami /groups` | No `S-1-5-32-544` line. `S-1-5-32-578` is an enabled group. The integrity level is `Medium`. |
| P2 | `$env:LOCALAPPDATA; $env:ProgramData`, and the compare of "Copy the engine" | Both have values. The file lists are equal. |
| P3 | `Get-VM -Id <VM ID>`; `Get-VHD -Path (Get-VMHardDiskDrive -VM (Get-VM -Id <VM ID>))[0].Path` | Both return. |
| P4 | `powershell -NoProfile -File "$engine\Test-TestVmLabSlots.ps1"` | Each slot passes. |
| P5 | `Add-Type -AssemblyName System.Security; $b = [Security.Cryptography.ProtectedData]::Protect([byte[]](1,2,3), $null, 'CurrentUser'); [Security.Cryptography.ProtectedData]::Unprotect($b, $null, 'CurrentUser') -join ','` | `1,2,3` |
| P6 | The login command of step 9, with `$engine` of the commit, for a slot that is `Running` | The command returns. With no slot that is `Running`, do this line as the first line of the attended cycle. |
| P7 | `powershell -NoProfile -File "$engine\Test-TestVmLease.ps1"` | `PASS` |
| P8 | Done in the visit, with the two accounts | `in use`, not `access denied` |
| P9 | `powershell -NoProfile -File "$engine\Get-TestVmReservation.ps1" -VmId <VM ID>`, after a lease write by the operator | The lease is read. |
| P10 | `powershell -NoProfile -File "$engine\Invoke-LabTest.ps1" -Slot <slot> -CheckOnly` | No problem |
| P11 | `. "$engine\TestVm.Runner.ps1"; $f = "$env:ProgramData\VilyaLabProbe"; $before = (Get-Acl $f).Sddl; Write-TestVmLease "$f\probe.lease.json" @{ version = 1; host_id = $env:COMPUTERNAME; generation = 2; state = 'Available' }; (Get-Acl $f).Sddl -eq $before` | `True`: the write passes, and the access list does not change. |

If P8 or P11 fails, stop and report on the issue. If P5 or P6 fails because of the credential, or P3 or P6 fails for a reason that is not a code gate, stop and report. Add no agent login and no password logon.
After P11 passes, the operator removes the probe folder: `Remove-Item -Recurse "$env:ProgramData\VilyaLabProbe"`.

### A cycle through the route

Copy the scenario and the payload to a run folder of the account, such as `AppData/Local/Vilya/LabRuns/<run>`. Then send one command:

```powershell
ssh "vilya-lab@$labHost" "powershell -NoProfile -File %LOCALAPPDATA%\Vilya\LabEngine\$commit\Invoke-LabTest.ps1 -Slot <slot> -ScenarioPath %LOCALAPPDATA%\Vilya\LabRuns\<run>\scenario.ps1 -PayloadPath %LOCALAPPDATA%\Vilya\LabRuns\<run>\payload -ArtifactsRoot %LOCALAPPDATA%\Vilya\LabRuns\<run>\out -OwnerRepo <owner/repository> -Issue <issue number>"
```

Then copy the `out` folder back to `local\lab\<run>` of the main clone with `scp -r`.
A failed step stops the run. Use no retry, no force, no Reconcile and no Resume.
`Reset-LabSlot.ps1` does not run through this route: it needs the operator at a console.

### Remove the route

The operator can do each of these at any time, in an elevated window:

- Stop the server: `Stop-Service sshd; Set-Service sshd -StartupType Disabled`.
- Remove one client key: delete its line in `C:\Users\vilya-lab\.ssh\authorized_keys`.
- Remove the rights of the account: `Remove-LocalGroupMember -SID S-1-5-32-578 -Member vilya-lab`, then `Disable-LocalUser vilya-lab`.

## Known limits

- **Guest shutdown on an evaluation image.** A guest with a Windows evaluation image shuts itself down about 60 minutes after it boots. Keep a scenario and its return under about 55 minutes after the last boot.
- **Do not click inside the window that does the run.** A click can pause the window output, and with it the run. The script tries to turn off QuickEdit for that window. The window stays so until you close it.
- **Path length.** The engine refuses an artifacts path of more than 148 characters. With the default folder, the main clone path can have 108 characters. The script checks this before the reservation.
- **Free space.** Reserve and each return refuse when the VM volume has less free space than their minimum in the slot settings.
- **One user at a time.** A manual test does not reserve the slot. Tell the orchestrator before and after it.

## Where the detail is

- The [lab session rule](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-lab/references/lab-session.md): who starts a lab run, and how.
- The [local files rule](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/local-files.md): where run files go.
- The [vl-lab skill](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-lab/SKILL.md): the rules for agents.
- The [engine README](https://github.com/jerrodtuck/vilya/blob/master/skills/vl-lab/resources/test-vm/README.md): the cycle, run checkpoints, the free-space gate, the operator reset and the recovery modes.
- The [60-minute shutdown evidence](https://github.com/jerrodtuck/vilya/issues/424#issuecomment-7902408180).
- The [runbook issue](https://github.com/jerrodtuck/vilya/issues/430).
