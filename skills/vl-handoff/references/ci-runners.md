# CI jobs run on the operator's runners (#450)

Apply this rule when you add or change a file under `.github/workflows/`.
It applies on Claude Code, Codex and Cursor. It changes no role or authority.

## The default and the exception

A job in a private repository runs on a self-hosted runner of the operator by default.
A GitHub-hosted runner needs the operator's yes for that workflow.
Give the link to that yes on the owning issue.
A yes for one workflow does not cover another workflow.

## Find the labels

The row `CI runner labels` in the Repo config of `docs/project-tracking/GITHUB-PROJECTS.md` gives the `runs-on` labels.
For a private repository, an example value is `self-hosted, windows`.
A second value can name the labels for Linux jobs.
For a public repository, the value is `hosted (public repository)`.

If the repository is private and the row is absent or empty, do not guess the labels.
Stop the workflow change and ask on the owning issue.

## Find if the repository is private

```bash
gh repo view --json visibility
```

If the command gives no result, the visibility is not known.
A repository with unknown visibility is not public.

## Three limits

1. **A public repository keeps hosted runners.** A self-hosted runner executes the code of a pull request on the operator's machine. That is acceptable only where the operator and the operator's agents open each pull request. A private repository that will become public changes its CI back to hosted runners before the release.
2. **A Linux job needs a Linux runner.** Examples are a job with a job container or a service container, such as tests on Postgres. A Windows machine can give a Linux runner through WSL or a Hyper-V virtual machine.
3. **A self-hosted runner is not clean.** State from one run can stay for the next run. Run a job in a container where it can. The job deletes what it makes.

## A runner is offline

The job waits. Do not change to a hosted runner automatically.
This default stays until the operator decides otherwise.

## What this rule does not do

It registers no runner, names no machine and changes no existing workflow.
It does not apply to night-shift, which already uses a self-hosted runner.

## The close-out check

[`vl-finish-feature`](../../vl-finish-feature/SKILL.md) reports each `runs-on` in the changed workflow files.
