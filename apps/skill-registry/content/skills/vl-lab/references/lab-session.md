# Lab session

Read this file first in a lab session. Then follow it.

## Who you are

A lab session starts a run on the shared lab VM for one issue.
The operator opened it.
You are not the orchestrator and not a worker.

## At the start

1. **Folder.** Work in the main clone of the repository, on the computer that has the lab. If you are in a worktree, stop and say so.
2. **Branch.** Read the branch, the commit and the status:

   ```bash
   git rev-parse --abbrev-ref HEAD
   git rev-parse HEAD
   git status --porcelain
   ```

   The branch must be the default branch. If it is not, stop and report on the owning issue.
   Do not change it: the main clone is also the orchestrator's folder.

## No change to the main clone

The main clone keeps its branch, its commit and its tracked files.
Run no git command that changes the clone: no checkout, switch, pull, merge, rebase, reset, stash, commit or push.
Change no tracked file.
The only git changes that you make are the fetch and the new worktree of [a run for an open PR](#a-run-for-an-open-pr).

## A run for an open PR

This section applies when the `PR:` line of the ask names a PR and its full head SHA.

1. Read the head of the PR:

   ```bash
   gh api repos/<owner>/<repo>/pulls/<n> --jq .head.sha
   ```

   If it is not the SHA of the ask, stop and report on the owning issue.
2. Make the PR check checkout `pr-<n>` in the worktree folder of your host, as
   [vl-merge-pr section 2](../../vl-merge-pr/SKILL.md#2-smoke--checkout-when-owed) says.
   Use its folder table and its commands that make the checkout.
   If the checkout `pr-<n>` is there already, do not change it. Use it only if the checks of step 3 pass.
   If a command that makes the checkout fails, stop and report on the owning issue.
   Do not delete or move a `pr-<n>` branch or folder.
3. Verify that the checkout is at the SHA of the ask, and that it has no change:

   ```bash
   git -C "<folder>" rev-parse HEAD
   git -C "<folder>" status --porcelain
   ```

   If the SHA is different, the status is not empty or a command fails, stop and report on the owning issue.
4. Stay in the main clone. The code under test is the code of the checkout.
5. Do not remove the checkout. The last command in the code block of that section removes it: do not run that command.
   `vl-prune` removes the checkout after the PR closes.

If the ask names no PR and the run needs code that is not on the default branch,
stop and report on the owning issue. Do not get the code yourself.

## A networked run

The `Network:` line of the ask names the lab hosts that the run reaches and the data that it changes there.
With a `Network:` line that is not `none`, the run is networked. The operator approved it by starting this session.
Pass the link of the ask as the network request: `-NetworkRequest <link>` on the run entry, or the block `network` with `request` in the session plan.
With `none`, or with no such line, do not ask the engine for a network.
Reach no lab host and change no data that the line does not name.

## The run

- Put the run files in `local/lab/<run>/` of the main clone, also for a run for an open PR.
- If a path is too long for the lab, stop and report on the owning issue.
- Follow [vl-lab](../SKILL.md) for the reservation, the run and the return. This file changes none of those rules.

## The end

1. Read the branch, the commit and the status of the main clone again.
   They must be the same as at the start, with one exception:
   after a run for an open PR, a new `??` line for the worktree folder of the checkout, or for a folder that contains it, is expected.
   An example is `?? .claude/`. It is not a difference.
   Say in the result that the status is the same, or say what is different.
2. Post one comment on the owning issue. Start it with `<!-- vilya-handoff:v1 mode=record-only -->`.
   The comment gives:
   - what ran, and for a PR its number and the SHA that you tested;
   - the outcome;
   - each evidence item that the ask names;
   - where the files are;
   - what is not verified.
3. Put evidence that must stay in `local/evidence/<issue>/`.
4. Then stop. Take no other work.

## The paste text of the ask

The orchestrator puts this text in its operator ask, and fills each `<...>`.
The operator opens a new session in the main clone on the lab computer, pastes the text and sends it.

```text
/vl-lab
Lab session for <owner/repo>, issue #<N>.
Run: <the run that is necessary>
Evidence: <the evidence to collect>
PR: <PR number and full head SHA, or none>
Network: <the lab hosts that the run reaches and the data that it changes there, or none>
Ask: <link to the operator ask comment>
Read references/lab-session.md of the vl-lab skill first and follow it.
```

On Codex the first line is `$vl-lab`.
