# One known folder for local files (#435)

Apply this rule on Claude Code, Codex and Cursor. It changes no role or authority.

## The folder

A local file is a file that a session makes and that does not belong in git.
Examples are drafts, temporary scripts, test output, evidence, logs, lab files and installers.

Put each local file in `local/` of the main clone.
Do not put it in a worktree, in the user profile or next to the repository.
A worktree is removed after its merge. The main clone stays.

A checkout goes in the worktree folder of the host. That folder is not a place for other local files.

From a worktree, this command gives the `.git` folder of the main clone.
The main clone is its parent folder.

```bash
git rev-parse --path-format=absolute --git-common-dir
```

The optional row `Local folder` in the Repo config of `docs/project-tracking/GITHUB-PROJECTS.md` gives another folder name.
Without the row, or with an empty value, the name is `local/`.

## The subfolders

| Folder | Content |
| --- | --- |
| `local/lab/` | Lab tool, builds, logs and settings |
| `local/installers/<version>/` | Each installer that is built |
| `local/evidence/<issue>/` | Test results and reports |
| `local/tests/<issue or run>/` | Temporary test output; can be deleted at any time |
| `local/scratch/<session or issue>/` | Drafts, temporary scripts and intermediate files; can be deleted at any time |
| `local/private/` | Files with logins; never posted or copied |

`local/tests/`, `local/evidence/` and `local/scratch/` each have one subfolder for each issue or run.
Workers of different issues write at the same time, so each worker uses only its own subfolder.

In `local/scratch/`, a worker of an issue uses the issue number.
A seat with no issue uses its chat name, for example `vilya-plan`.
If a scratch file must stay, the session that made it moves it to `local/evidence/<issue>/`.
If a scratch file has no further use, that session deletes it.

`local/lab/` holds the product's own lab or lab configuration; the shared Windows lab engine belongs to Vilya ([vl-lab](../../vl-lab/SKILL.md)) and keeps its own state.

## A Claude Code worker in an isolated worktree

This case replaces "Put each local file in `local/`" for one worker only: a Claude Code worker in an isolated worktree.
The host refuses the Write tool on a path in the main clone for that worker.

- The worker does not write to `local/` of the main clone.
- The worker keeps its short-lived files in the host scratch folder and deletes them.
- The worker gives its results on the owning issue.
- The worker starts no lab run. It prepares the change and asks for the run on the owning issue. A session in the main clone runs the lab.
- If evidence must stay, the worker does not delete it. The completion comment says so and gives the scratch path.
  Write a path in the user profile with `%USERPROFILE%`, not with the user name.
- The orchestrator, which runs in the main clone, saves that evidence in `local/evidence/<issue>/` at acceptance.

A seat in the main clone writes to `local/` as before.

Limits: the refusal was observed on Claude Code on Windows on 2026-12-28, with the Write tool (#449).
In the same observation, shell commands that wrote to `local/` were permitted. That is not permission to use them here.
The Edit tool, Codex and Cursor were not tested.

## What this rule does not move

These items stay where their owner put them:

- State of a shared machine-level tool. An example is the lease and journal state of the shared lab engine and its guest run folders.
- Credentials that an ADR placed. Examples are the lab DPAPI files in `%LOCALAPPDATA%\Vilya\Lab` and the recovery login in 1Password (ADR 2026-12-19, #402).
- Tool-owned data, such as Docker data and package caches.

## Protection of `local/`

`git clean -x` and `git clean -X` delete ignored files, and `local/` is ignored.
Do not run them in the main clone without an explicit exclusion of `local/`.
With `-x`, the option `-e local/` is such an exclusion.
With `-X`, the option `-e` adds an ignore pattern, so it does not protect the folder.
This statement about `-X` comes from the git documentation. It was not tested for this rule.

No seat deletes `local/` content other than these two:

- `local/tests/` of its own issue.
- `local/scratch/` of its own session or issue.

## `local/private/`

`local/private/` is permitted for product files with logins.

- Never post or copy its content.
- Restrict access to the owner, SYSTEM and Administrators.
- Do not copy it into a worktree.
- Do not list it in `.worktreeinclude`.

## Stops

- An evidence path for a lab run must be shorter than the path limit of the lab engine. If it is not, stop and report on the owning issue.
- One known case is not a stop: [a Claude Code worker in an isolated worktree](#a-claude-code-worker-in-an-isolated-worktree). That worker uses the host scratch folder.
- In each other case, if a host refuses a write to `local/`, stop and report on the owning issue. Select no other location.
- Never use a shell write to go around a refused Write tool call.

## The two lines of a repository

Each repository has these two lines. Setup generates both with the configured folder name.

- In `.gitignore`: `/local/`
- In the agent instruction file (`AGENTS.md`, `CLAUDE.md` or the equivalent of the host):
  `Local files that do not belong in git go in local/ of the main clone, never in a worktree. Rule: https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/local-files.md`

The rule text stays in Vilya only. A repository does not copy it.

## Adoption in a repository (#438)

The first seat that starts in a repository without one of the two lines reports that and proposes both lines.
The same seat offers the operator a list of the old files of that repository.
Follow the [adoption procedure](local-files-adoption.md) for both steps.
Nothing is moved or deleted without the operator's yes for that list.

Instruction delivery and source checks do not prove that a session obeys this rule.
Record actual observed behavior separately.
