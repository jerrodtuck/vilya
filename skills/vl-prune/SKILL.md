---
name: vl-prune
description: >-
  Orchestrator cleanup for feature worktrees + leftover local branches — Cursor daytime
  (%USERPROFILE%\.cursor\worktrees\REPO\ISSUE-*), gated Cursor probes (probe/* /
  *-probe-*), Claude chips (.claude/worktrees on claude/*), and Claude daytime
  (.claude/worktrees on feat|fix|docs/ISSUE-*). Dry-run by default; --apply removes
  eligible worktrees after squash-merge and authorizes scoped kills of lock holders whose
  cmdline names that worktree, plus removal of each eligible worktree's chip-labelled and
  orphaned per-worktree Docker containers, volumes and images. Use when the user says "prune", "prune worktrees",
  "/vl-prune", or after /vl-merge-pr hands off cleanup. Run from the main clone —
  never from inside a worktree being removed.
codex-support: "codex-adapted"
codex-notes: "Codex managed trees use archival by attachment identity; no filesystem deletion."
codex-invocation: "$vl-prune"
codex-prerequisites: "Codex orch seat, authorized close-out and managed attachment/archive tools."
---

# Prune (any stack)

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.


## Codex managed-worktree path

Only `vl-orch-codex` may use this path; architect, router, planner and workers
decline. Use `$vl-prune` for dry-run, `$vl-prune --apply` for authorized close-out.
For Codex-managed trees follow this section and **stop**; never fall through to the
legacy filesystem removal, orphan scans, branch deletion or process-kill flow below
(step 5's Docker rows are the one exception).

1. Discover attached trees via `list_artifacts` in the owning chat. Use the exact
   returned worktree `identityKey`, not a guessed directory or branch glob. If the
   attachment belongs to the parent orch, that chat owns archival.
2. Dry-run reports identity, branch, PR/close-out evidence, dirty/ignored work and
   eligibility. List files outside the local folder with the §4a report; it applies to
   Codex trees and changes nothing. Verify no active worker still needs it and authorized close-out is
   complete; an open PR or idle worker alone is not abandonment. Preserve needed
   ignored files separately because the recovery snapshot excludes them.
3. On `--apply` re-check eligibility and call `archive_worktree` with the exact
   identity as `root` (and attached PR identity keys when required). The app saves
   recoverable commits/local changes/non-ignored untracked files before removal.
   Primary, pinned or shared checkouts and initialized submodules/embedded Git
   repositories can be ineligible; honor the current tool restriction and report
   refusal. No manual deletion, force removal, or lock-holder kills as fallback.
4. Verify archive result. For recovery use `restore_worktree` with that archived
   identity; inspect the returned path/status/HEAD before resuming (saved changes
   may be snapshot commits, not unstaged files). Registration failure uses
   `attach_worktree` with the returned workspace path. Chat `set_thread_archived`
   is a separate UI action and does not prove worktree cleanup.
5. After a verified archive, apply the Docker rows of §3b, §5b and §5c to that tree's
   branch and folder. This is the only part of the flow below that applies to Codex trees.

> Companion: [/vl-merge-pr](../vl-merge-pr/SKILL.md) squash-merges and **hands off** here;
> [/vl-start-feature](../vl-start-feature/SKILL.md) creates the worktrees this skill removes;
> Repo name / default branch come from
> `docs/project-tracking/GITHUB-PROJECTS.md` (or `gh repo view`).

## Seat check — read before § Why this exists

`/vl-prune` is **orchestrator-only**. If this session is seated as `/vl-arch`, `/vl-plan`,
`/vl-ask`, or any seat that is not `/vl-orch-cursor` / `/vl-orch-claude` / `$vl-orch-codex`, **decline** — one line:
"prune is orch-owned; run it from the `/vl-orch-cursor` / `/vl-orch-claude` / `$vl-orch-codex` session" — and stop.
Do not discover candidates, remove worktrees, or kill processes from here. This file's steps
below do not outrank the seat's Never list just because they're written down (the #306 failure:
a `/vl-arch` session ran `/vl-merge-pr` and `/vl-prune --apply` because this skill's body read
like license to proceed).

## Why this exists

Feature worktrees live under these roots:

```text
%USERPROFILE%\.cursor\worktrees\<repo>\<issue#>-<slug>   # Cursor daytime (/vl-start-feature)
%USERPROFILE%\.cursor\worktrees\<repo>\*-probe-*         # gated Cursor probes (see §3a)
<main-clone>\.claude\worktrees\<slug>                    # Claude — chips OR daytime
```

The PR check checkout of `/vl-merge-pr` is `pr-<n>` in one of these roots:

```text
<main-clone>\.claude\worktrees\pr-<n>
%USERPROFILE%\.cursor\worktrees\<repo>\pr-<n>
```

**Branch naming is not the same as the folder root:**

| Who created it | Worktree root | Branch |
|----------------|---------------|--------|
| Cursor daytime | `.cursor/worktrees/<repo>/` | `feat\|fix\|docs/<issue#>-*` |
| Cursor **probe** (gated) | `.cursor/worktrees/<repo>/` | `probe/*` (and/or probe-shaped folder) |
| Claude **chip** (`spawn_task` / agent-view) | `.claude/worktrees/` | `claude/*` |
| Claude daytime (`/vl-start-feature`) | `.claude/worktrees/` | `feat\|fix\|docs/<issue#>-*` |
| PR check (`/vl-merge-pr`) | the worktree folder of the host, folder `pr-<n>` | `pr-<n>` |

**Prune owns the five rows above.** It does **not** touch manual Claude Code `--worktree`
pools (those are on `worktree-*` branches) or **arbitrary** Cursor Parallel / Best-of-N pools —
only the gated probe patterns in §3a. A registered worktree of the repository that matches no
row is listed as `not removed: unknown name`. Prune does not remove it. The main clone is not listed.
**Cursor Archive** and **Claude "delete session"** do
**not** reliably remove chip folders — after squash-merge, the worktrees plus their local
`feat|fix|docs/<issue#>-*` or `claude/*` branches pile up until you prune. Probe leftovers after dogfood
likewise pile under `.cursor/worktrees/<repo>/` until prune.

**Cadence:** with **Auto-archive on PR close** enabled (Claude Code Desktop), a merged
chip's session archives itself — the process stops and the checkout detaches without you.
What remains is only folders + local branches, so the intended rhythm is a **periodic
`--apply` after a merge batch**, not per-merge ceremony. **Threshold for normal hygiene:**
recommend `/vl-prune --apply` (or even flag a dry-run check) only once a dry-run would show
**≥5 eligible worktrees/orphans** for this repo. Below 5, leftovers are optional / silent —
neither `/vl-merge-pr` nor the orch seats should nag per-merge; a dry-run costs nothing and
may still be run anytime, but it is not "required hygiene" until the count hits 5. The
session-liveness gate (gate 3) keeps `--apply` safe regardless of timing.

## 0. Where to run

- **Always from the main clone** (or any checkout that is *not* the worktree you are
  about to remove).
- If your cwd is inside a candidate worktree: stop, switch to the main clone, re-run.
  Never `git worktree remove` the tree you are standing in.

## 1. Invocation

| Prompt | Effect |
|--------|--------|
| `/vl-prune` · "prune worktrees" · "what can we prune?" | **Dry-run** — list eligible paths + branches, touch nothing; preview `would kill PID …` when a lock holder is detected |
| `/vl-prune --apply` · "prune worktrees, apply" | Remove what the dry-run would list; **`--apply` authorizes scoped lock-holder kills** on eligible rows (see §5a) |

Always show the dry-run table first. With `--apply`, re-check eligibility immediately
before each delete (remote/PR state can change).

Optional scope (when the operator names it):

- One issue: `/vl-prune 36` / `/vl-prune --apply 36`
- One repo folder name when multiple products share the machine
- `--probes-only` is nice-to-have (list/remove only §3a rows); not required — probe rows are
  simply additional eligible rows under the pattern

## 2. Discover candidates

1. Resolve `<repo>` short name (`gh repo view --json name -q .name`, or the leaf of
   `nameWithOwner`).
2. **`git worktree list --porcelain` from each relevant checkout is the source of truth** —
   register every worktree with its path and branch:
   - **Cursor daytime** (`/vl-start-feature`):
     `%USERPROFILE%\.cursor\worktrees\<repo>\<issue#>-<slug>` on `feat|fix|docs/<issue#>-*`
     (bash: `$HOME/.cursor/worktrees/<repo>/`).
   - **Cursor probes** (§3a): same `.cursor/worktrees/<repo>/` root — folder and/or branch
     match the probe recipe (include orphans that match).
   - **Claude chips** (`spawn_task` / agent-view):
     `<main-clone>\.claude\worktrees\<slug>` on `claude/*`.
   - **Claude daytime** (`/vl-start-feature` under Claude):
     `<main-clone>\.claude\worktrees\<slug>` on `feat|fix|docs/<issue#>-*`.
   - **PR check** (`/vl-merge-pr`): folder `pr-<n>` in one of the two roots above, on branch
     `pr-<n>` with the same `<n>`.
3. Also scan those roots on disk for **orphan folders** (on disk but absent from
   `worktree list` — leftover after a failed/locked remove): `$HOME/.cursor/worktrees/<repo>/`
   and `<main-clone>/.claude/worktrees/`. Orphans
   still count.
4. When `docker` answers on this machine, take one Docker inventory for §3b (skip with a
   note when Docker is not installed or not running):

   ```bash
   docker ps -a --size --format '{{.ID}}\t{{.Names}}\t{{.State}}\t{{.Size}}\t{{.Labels}}'
   docker volume ls --format '{{.Name}}\t{{.Labels}}'
   docker image ls -a --no-trunc --quiet
   docker system df -v   # volume sizes
   ```

   Deduplicate the image IDs, then run `docker image inspect <image-id> …` for JSON
   `Id`, `RepoTags`, `Size` and `Config.Labels`. Image-list formatting does not expose
   `.Labels`; do not treat missing inspection data as an empty label map. Report failed
   inspections as skipped. Retain each image's full ID and classify all its tags before
   removal; a protected tag protects the entire image. Deduplicate removal by full ID.

## 3. Eligibility (all must hold)

| # | Gate | Fail → |
|---|------|--------|
| 1 | Worktree is one of ours: (a) Cursor tree (`.cursor/worktrees/<repo>/` with a `<digits>-…` folder) on `feat\|fix\|docs/<issue#>-*`, **or** (b) Cursor **probe** (§3a), **or** (c) Claude chip (`.claude/worktrees/` on `claude/*`), **or** (d) Claude daytime (`.claude/worktrees/` on `feat\|fix\|docs/<issue#>-*`), **or** (e) PR check (folder and branch `pr-<n>`, same `<n>`, in the worktree folder of the host) | `not removed: unknown name` |
| 2 | Path is not cwd (nor a parent of cwd) | skip + warn |
| 3 | **Session liveness — required for every `.claude/worktrees/*` row**: query `mcp__ccd_session_mgmt__list_sessions` and confirm **no non-archived session** has this worktree's path or branch. A match means live, **regardless of `isRunning`** — sessions report `isRunning: false` between turns while still holding their worktree; only archived/deleted sessions release it | skip (live session) |
| 4 | No **open** PR for the worktree's branch head (`feat\|fix\|docs/<issue#>-*` **or** `claude/*` **or** `probe/*`) | skip |
| 5 | Closed out: merged/closed PR for that head, **or** remote branch gone (`git ls-remote --heads origin <branch>` empty), **or** `git merge-base --is-ancestor <branch> origin/<default-branch>` | skip (unmerged) |
| 6 | Worktree clean (`git status --porcelain` empty) on `--apply` | skip (no default `--force`) |

**PR check rows:** gates 4 and 5 are one gate. PR `<n>` is merged or closed. Read its state:

```bash
gh api repos/<owner>/<repo>/pulls/<n> --jq .state
```

`closed` passes. It includes a merged PR. `open`, or no result, means skip. The branch `pr-<n>`
has no remote branch, so the other tests of gate 5 do not apply to this row.

**Commit test for PR check rows:** this is also part of gate 5. A person can make a commit on
`pr-<n>`. Each commit on the branch must be in the head of PR `<n>`:

```bash
git fetch origin "pull/<n>/head" && git rev-list "pr-<n>" --not FETCH_HEAD
```

| Result | Verdict |
|--------|---------|
| Exit 0 and no output | The row passes. |
| Exit 0 and one or more commit IDs | `skip: local commits`. Print each commit below the row with `git log --oneline --no-walk <id> …`. |
| The fetch fails, or a command gives an error | `skip: not checked`. Prune skips the row. |

**Do not require `claude/*` for `.claude/worktrees/`** — that would skip every daytime tree.
Never delete locals outside that pairing. Never delete the default branch.

### 3a. Gated Cursor probes (#287)

**Do not** prune arbitrary Best-of-N / Parallel pools. **Do** treat a row as a probe candidate
when **all** of the following hold:

1. Path is under `.cursor/worktrees/<repo>/` (Windows or POSIX separators).
2. **Either** the leaf folder matches a probe shape **or** the branch is `probe/*`:
   - folder glob: `*-probe-*` (contains `-probe-`), **or** `bon-probe-*`, **or**
     `model-switch-probe-*`
   - branch: starts with `probe/` (e.g. `probe/bon-isolation`)

Probe candidates then face the **same** gates 2–6 as normal rows (not cwd, closed-out, clean
on `--apply`). Session-liveness (gate 3) does not apply — these are not `.claude/worktrees/*`.

**Dry-run verdict** for rows that pass: `eligible (probe)`. `--apply` removes them like any
other eligible row (including §5a scoped lock-holder kills).

**Recipe (testable):** `isCursorProbeCandidate` in
`apps/skill-registry/src/features/orchestrator/prune-probe-eligibility.ts` — folder/branch
matching only; closed-out / clean / not-cwd remain agent-side git checks.

**Still skip** (not probe candidates): Cursor BoN folders without those patterns (e.g. random
Task pool names under `.cursor/worktrees/`), `worktree-*` Claude pools, anything outside
`.cursor/worktrees/<repo>/`.

### 3b. Docker items of an eligible worktree (#395)

Chips label their Docker items `project=<repo-short>` and `chip=<branch>`
([/vl-chip](../vl-chip/SKILL.md) §2e) and remove them at close-out
([/vl-finish-feature](../vl-finish-feature/SKILL.md) §7a). Prune removes what remains.
Only a worktree that passes gates 1–6 gets Docker rows. Classify each inventory item
against that worktree:

| Match | Verdict |
|-------|---------|
| `chip=` label equals the worktree's branch or folder, and `project=` matches this repo | `eligible (chip label)` |
| No `chip=` label; name is the worktree's default Compose name — image or container `<worktree>-…` (e.g. `<worktree>-dev`), volume `<worktree>_…` (e.g. `<worktree>_venv`) — and any `com.docker.compose.project` label equals the worktree's Compose project | `eligible (orphan)` |
| A matching item with a `project=` label for another repo | `skip (other project)` |
| A matching item with `shared=true` (shared image, package cache) | `skip (shared)` |
| A matching container that is running | `skip (running)` |
| Anything else (another chip, the project's shared image, unlabelled unrelated items) | not listed |

A `chip=` label without a nonempty `project=` label is not ownership evidence; do not
remove that item or fall back to orphan matching. Legacy orphan matching applies only
when no `chip=` label exists, under the separate name/Compose rule above.

`<worktree>` is the folder's Compose project name: lowercase, only `a-z 0-9 _ -`, no leading
`-` or `_`. A name match belongs to the **longest** matching folder: pass the main clone and
every other worktree folder, so `foo` never claims `foo-bar_venv`.

**Recipe (testable):** `classifyDockerItem` in
`apps/skill-registry/src/features/orchestrator/prune-docker-eligibility.ts` — label and name
matching only; worktree gates and the `docker` calls stay agent-side.

## 4. Dry-run output

For each candidate print one row:

```text
PATH | BRANCH | PR | REMOTE | VERDICT
...  | feat/36-… | MERGED #58 | gone | eligible
...  | (orphan) | — | — | eligible (orphan folder)
...  | probe/bon-… | — | gone | eligible (probe)
...  | feat/59-… | OPEN #59 | present | skip (open PR)
...  | feat/224-… | MERGED #239 | gone | eligible   # daytime leftover
...  | claude/… | — | — | skip (live session)
...  | pr-61 | MERGED #61 | — | eligible   # PR check checkout
...  | pr-62 | CLOSED #62 | — | skip: local commits   # commits printed below the row
...  | worktree-spike | — | — | not removed: unknown name
```

Under each eligible worktree row, list its §3b Docker rows with sizes:

```text
  docker | KIND | NAME | SIZE | VERDICT
  docker | image | <worktree>-dev:latest | 1.52GB | eligible (orphan)
  docker | volume | <worktree>_venv | 840MB | eligible (orphan)
  docker | container | <worktree>-dev-run-1a2b | 12MB | skip (running)
  docker | volume | uv-cache | 3.1GB | skip (shared)
```

End with counts: `N eligible · M skipped · D Docker items (≈S GB) · apply with /vl-prune --apply`.

When a dry-run detects a lock holder on an **eligible** row, add a preview line (do **not**
kill):

```text
would kill PID <pid> (<name>) for <path>
```

## 4a. Local files report (#437)

The dry run also lists files that a work unit left outside the local folder of the main clone
([local files rule](../vl-handoff/references/local-files.md)). This section is a report.
It copies nothing, moves nothing, deletes nothing and changes no verdict. `--apply` removes
the same worktrees, branches and Docker items as it does without this section.

1. From the main clone, run the check of [/vl-finish-feature](../vl-finish-feature/SKILL.md) §7b,
   the bundled [local-leftovers.mjs](../vl-finish-feature/scripts/local-leftovers.mjs), with the
   path of each candidate worktree:

   ```bash
   node <absolute-vl-finish-feature>/scripts/local-leftovers.mjs "<worktree path>" "<worktree path>" …
   ```

2. Print each output line below the dry-run table:

   ```text
   LEFTOVER | worktree | ignored | <path>
   LEFTOVER | main clone | untracked | <path>
   NOT CHECKED | <location>
   ```

   A `LEFTOVER` line is an untracked path, or an ignored path that is not known build output.
   The script has the one definition of known build output. It prints paths, never file content.
3. If an **eligible** worktree has an `ignored` line, add this line below it:
   `--apply removes this worktree and this path with it`. The operator saves a result by hand
   to `local/evidence/<issue>/` before `--apply`. Prune does not save it.
   An `untracked` path already fails gate 6, so that worktree stays.
4. Always print each `NOT CHECKED` line. This call does not see the user profile, Temp or the
   scratch folder of the host, and it does not check an orphan folder. Do not report full coverage.
5. Add the number of leftover paths to the counts line of §4: `· L leftover paths`.

With `--apply`, the dry-run table and this report come first, as §1 requires.
If the script prints `STOP`, report that the local files report did not run, and continue.

## 5. Apply

For each **eligible** row (including `eligible (probe)`), in the main clone:

```bash
# registered worktree
git worktree remove "<path>"          # add --force only if the operator explicitly asked

# orphan folder (not in worktree list)
# Windows: Remove-Item -LiteralPath "<path>" -Recurse -Force
# Unix:    rm -rf "<path>"

# matching local branch still present
git branch -D "<branch>"              # paired feat|fix|docs/<issue#>-*, claude/*, probe/*, or pr-<n>

git fetch --prune
```

- Prefer `git worktree remove` before deleting the directory.
- If remove fails because the path is locked: follow **§5a**. `--apply` already authorizes
  scoped kills for that eligible row — no second operator ask. Do not invent force deletes
  that skip eligibility.
- Re-run dry-run at the end and show what remains (including any kills performed).

## 5b. Apply — Docker items

For each eligible worktree, inspect each exact object's current labels and container
running state, then re-check its §3b rows immediately before removal. Skip inspection
failures or unknown state. Remove only
`eligible (chip label)` and `eligible (orphan)` rows, in this order:

```bash
docker rm <container-id> …     # stopped containers only; no -f
docker volume rm <volume> …
docker image rm <image-id> …    # no -f; an image still in use stays
```

- Never touch `skip (…)` rows: another project's items, running containers, `shared=true`
  items. The project's shared image and unlabelled unrelated items are never rows at all.
- Report a running container by name for the operator to stop; prune does not stop it.
- A failed removal (in use, missing) is a reported skip, not a reason to force.
- Report each removed item (kind, name, size) and the total size freed.

### 5c. Operator step — compact Docker Desktop's disk (Windows)

Docker Desktop keeps its data in a WSL virtual disk (`docker_data.vhdx`). That file does
not shrink when images and volumes are removed. After a large prune, tell the operator
the space comes back only after compaction, which is an operator step (prune never runs it):

```powershell
wsl --shutdown
Optimize-VHD -Path "<path>\docker_data.vhdx" -Mode Full   # elevated; Hyper-V module
```

The usual path is `%LOCALAPPDATA%\Docker\wsl\disk\docker_data.vhdx`; confirm it on the machine.

## 5a. Lock holder — Permission denied on a locked worktree

After `/vl-merge-pr`, folder delete can return **Permission denied** even though the PR is
merged, because a live process still holds the worktree open. **`--apply` implies kill** of
lock-holder processes for **eligible** rows only — that flag is the authorization. No second
ask.

Two cases before/around the kill path:

**Claude chip (`.claude/worktrees/<slug>`)** — the chip's own **session process** holds its
worktree while that session is still alive. Gate 3 already skips live / non-archived sessions;
**close the chip session in the UI** (agent view / background sessions) so the row can become
eligible. Do **not** kill past a live-session skip. Only when the row is eligible and a
hold remains (UI close wasn't enough), use the PID hunt below.

> **"Device or resource busy" on a chip tree** usually means a **not-yet-archived session**
> still holds it (even with `isRunning: false` — see gate 3). Archive/delete that session so
> eligibility can pass; do not force-delete past the gate.

**Cursor (`.cursor/worktrees/<repo>/<issue#>-*` or probe folders)** — a leftover
`cursor-agent-worker` `node.exe` keeps the worktree open even after the chip is closed /
Archived. This is the common sticky case that motivated `--apply` ⇒ scoped kill. Eligible
probe rows get the same scoped-kill treatment.

On `--apply`, when remove hits Permission denied / a known worker lock on an **eligible**
row:

1. **Eligibility already passed** — do not skip gates to force-delete live work.
2. **Identify the holder** — find PIDs whose command line names **that** worktree path (for
   Cursor, also `cursor-agent-worker` / `--worker-dir`):

   ```powershell
   $wt = "<full worktree path>"   # .cursor\worktrees\<repo>\<issue#>-<slug>  OR  .claude\worktrees\<slug>
   Get-CimInstance Win32_Process |
     Where-Object { $_.CommandLine -like ("*{0}*" -f $wt) } |
     Select-Object ProcessId, Name, CommandLine
   ```

   Confirm the cmdline actually names **this** worktree. Never kill a process that does not.
3. **Kill those PIDs** — no second operator ask (`--apply` is the consent):

   ```powershell
   Stop-Process -Id <pid> -Force
   ```

   Report every kill in the prune output: `killed PID <pid> (<name>) for <path>`.
4. **Re-remove** the worktree / folder (and paired local branch as usual).

**Still forbidden**

- Auto-kill on dry-run (preview only: `would kill PID … for <path>`)
- Killing processes that do not name the target worktree
- Broad "kill anything blocking" on the machine
- Skipping eligibility gates to force-delete live work

Closing the chip / Cursor Archive is **not** always enough (Cursor's worker outlives it).
If no matching PID is found and the path stays locked, skip the row, report that, and
continue others.

## 6. Honesty bar

- Dry-run is the default; `--apply` is explicit — and on eligible rows it **authorizes
  scoped lock-holder kills** (report every kill: PID + path).
- Dry-run must preview `would kill PID … for <path>` when a lock holder is detected; never
  kill on dry-run.
- Say when you skipped dirty / open-PR / cwd-inside / live-session / still-locked (no
  matching PID) rows.
- Do not claim Cursor Archive or Claude delete cleaned these paths.
- Never treat "no PR + no commits + clean" as death evidence for a chip tree — that is
  exactly what a freshly started chip looks like; only the session-liveness gate (gate 3)
  can clear a `.claude/worktrees/*` row.
- Never kill processes that do not name the target worktree; never skip eligibility to
  force-delete.
- Docker cleanup follows the worktree's eligibility: no Docker rows for a skipped worktree.
  Never remove another project's items, a running container, `shared=true` items or the
  project's shared image. Report sizes freed, and say that `docker_data.vhdx` still needs
  operator compaction (§5c) before the disk space returns.
- The local files report (§4a) only reports. Print its `NOT CHECKED` lines, and never claim that
  it covers the user profile, Temp or an orphan folder. Prune saves no result.
- Never claim prune cleans **all** Cursor BoN / Parallel pools — only §3a gated probes
  (`eligible (probe)`); arbitrary pool worktrees are `not removed: unknown name`.
- After `/vl-merge-pr`, `/vl-prune --apply` (or a dry-run the operator reviews) is normal
  hygiene **once eligible rows hit ≥5** — not an in-place delete from the feature worktree
  chat, and not a per-merge ritual below that threshold.

## New-model recalibration

Apply this section only when the operator asks about a newly released model or a
routing recalibration. Route execution to the Vilya Codex orchestrator and require
it to read the full model routing and repair contract at `../vl-orch-codex/references/model-routing.md` in full.
This skill keeps its normal lane and grants no paid API, deployment or publication
authority.

Screen current independent benchmark evidence and official model capabilities and
pricing before running Vilya tests. Challenge the lowest applicable proven seat first.
Run only the smallest matched fixture needed to test what external data cannot show:
skill adherence, repair rate, accepted workflow cost or native Codex transfer. Promote
only after accepted evidence and focused native confirmation; ties, incomplete runs
and exhausted limits keep the incumbent.

The website is the evidence and policy surface, not a paid-execution control. Keep
credentials and launches operator-only. Publish the sanitized result, limitations and
routing change on `/evaluation`; update affected skills only when evidence changes the
route. This avoids repeating a full model tournament for every release.
