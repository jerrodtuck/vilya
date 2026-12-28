# Adoption of `local/` in a repository (#438)

This procedure belongs to the [local files rule](local-files.md).
It changes no role or authority, and it gives no permission to write in another repository.

## When a seat does this

A repository has adopted the rule when it has [the two lines](local-files.md#the-two-lines-of-a-repository).
The first seat that starts in a repository without one of the lines does step 1 and step 2.
When a repository has the two lines but not the full folder set, a seat does [step 3](#step-3-create-the-folder-set).
The full set is each folder of the layout and `local/README.md`.
Do the check only in the repository of your seat.

## Step 1: propose the two lines

1. Read `.gitignore` and the agent instruction files at the repository root.
2. If a line is absent, tell the operator which line is absent.
3. Propose both lines through the normal PR path of that repository.

Do not commit the lines by yourself.
If an open issue or PR of that repository already proposes the lines, give its link and do not propose them again.
Site Setup generates both lines with the configured folder name.

## Step 2: offer the old-file list

An old file is a local file of this repository that is outside `local/`.

1. In the same report, offer the operator the old-file list of this repository.
2. Record the operator's answer in the issue or PR that proposes the two lines.
3. If the answer is no, do not make the list.

A later seat reads the recorded answer and does not offer again.

## Step 3: create the folder set

The main clone of an adopted repository has each folder of [the layout](local-files.md#the-subfolders) and a short `README.md` in `local/`.
No worktree has these folders, and nothing is added to git.

Run this command with [local-layout.mjs](../scripts/local-layout.mjs) of the installed `vl-handoff` folder:

```bash
node "<vl-handoff>/scripts/local-layout.mjs" "<path in the repository>"
```

The script writes in the main clone only, also when the path is in a worktree.
A [Claude Code worker in an isolated worktree](local-files.md#a-claude-code-worker-in-an-isolated-worktree) does not run it.

- It reads the folders from the table of the rule. It creates the first level only; a session makes `<issue>` and `<version>` folders when it needs them.
- It writes `local/README.md` from the same table, only if the file is absent. It never replaces it, and it says when the file is older than the rule.
- It limits `local/private/` to the owner, SYSTEM and Administrators, only when it creates that folder. It does not check or change the access of a folder that exists.
- It creates nothing if git does not ignore the folder. Run it again after the PR with the two lines is merged.
- It is safe to repeat. It changes no folder and no file that exists.

Give its output lines in your report. `local/` in these lines is the configured folder name.
A `STOP` line does not stop the session start: report the line, continue, and select no other location.

## How to make the list

Make the list only after the operator says yes to the offer.
The list is a proposal. While you make it, only read: do not move, delete, rename or change a file.

### Where to look

The list is for one computer. Write the computer name in the list.
Look in these places on that computer:

- The main clone outside `local/`. `git status --short --ignored` shows the untracked and ignored files and changes nothing.
- Each worktree of the repository. `git worktree list` shows them.
- The folder that contains the main clone.
- The user profile.
- The temporary folder of the system and the scratch folder of the host.

List a file only if you can show that it belongs to this repository.
Evidence is a script, a setting or a document of the repository that names the path, or a file name with the repository or product name.

### What stays out

Do not list an item that [the rule does not move](local-files.md#what-this-rule-does-not-move).
Do not list a file that git tracks.

### The groups

A group is the files of one kind in one place.
Give each group one row with these columns:

| Column | Content |
| --- | --- |
| Group | A short name and the kind of file |
| Place | The folder. Write a path in the user profile with `%USERPROFILE%`, not with the user name. |
| Size | The number of files and the total size |
| Newest | The date of the newest file |
| In use | Yes, no or not known, with the evidence |
| Proposal | One of the three proposals below |
| Reason | Why this proposal |

Do not print or post the content of a file. The list has names, counts, sizes and dates only.

### The proposal for each group

- **Move.** Name the target [subfolder of `local/`](local-files.md#the-subfolders). A group with logins goes to `local/private/`.
- **Delete.** Propose this only for a group that the repository can make again or that has no further use. A deletion is permanent, and the list says so.
- **Move in a planned stop.** Use this for each group that a running program uses.

If you cannot show the owner of a group, or you are not sure that the rule applies to it, put it in a separate part `Not decided`.
Give the reason and no proposal. The operator decides.

### Files that a running program uses

Mark a group as in use when one of these is true:

- A running process has its working folder or its command line in the place.
- A service or a scheduled task names the place.
- A setting of a running program names the place.

Do not test this with a move or a rename.
A file that a running program uses moves only in a planned stop.
The operator sets the time of the stop. Write these steps in the issue before the stop:

1. Stop the program.
2. Move the files.
3. Change each setting, task and script that names the old place.
4. Start the program.
5. Check that the program is healthy and reads the new place.
6. If the check fails, return the files and the settings to the old place.

Do not stop a program for a move outside a planned stop.

## Where the list goes

Post the list on an issue of that repository. Use the normal route of that repository for a new issue.
That issue owns the decision and the work.

## The operator's yes

Nothing is moved or deleted without the operator's yes for that list.

- The yes is on the issue of the list. If the operator says it in chat, record the operator's words and the date there.
- A yes applies only to the groups that it names, in that list, on that computer.
- A group without a yes stays where it is.
- A change to the list after the yes needs a new yes for the change.

## After the yes

The move is work of that repository. It goes through the board and the orchestrator of that repository.

1. Move each approved group to its target. Do not leave a copy in the old place.
2. Compare the number of files and the total size with the list.
3. Change each path that names the old place.
4. Report the result on the issue.

If a group is not as the list shows it, stop and report on the issue.
Obey the [protection of `local/`](local-files.md#protection-of-local) and the rules for [`local/private/`](local-files.md#localprivate).
