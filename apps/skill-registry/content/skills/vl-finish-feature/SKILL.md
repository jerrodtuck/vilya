---
name: vl-finish-feature
description: Close out a feature branch on any stack — tests green, PR that Closes the issue, spec status, changelog fragment. Use when the user says "wrap up", "finish the feature", "ship it", "open the PR", or the implementation work on an issue is done. Pairs with /vl-start-feature.
codex-support: "codex-adapted"
codex-notes: "Shared quality gates plus Codex PR attachment and durable worker reporting."
codex-invocation: "$vl-finish-feature"
codex-prerequisites: "Assigned checkout, test toolchain, GitHub access and PR attachment tool."
---

# Finish Feature (any stack)

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.


## Codex worker close-out

Read and apply the full [accepted worker completion contract](../vl-orch-codex/references/model-routing.md#accepted-worker-completion-368). Define the accepted unit boundary in the brief. Keep related review/repair continuity until acceptance; then return compact result/evidence and needed environment/ownership state, and give unrelated work a new compact brief. Completion does not authorize archival, deletion or unsupported context release.

Use `$vl-finish-feature` or read/apply this source from the assigned absolute
checkout. The ordered shared gates below still apply, including tests, fresh-base
verification, mandatory crucible, fragment, routing and observed PR keyword.
Invoke the skill of section 5 with its `$` form when discovered, or read
and apply its full source; report findings/remediation and readiness, not an invocation
claim. No worker dispatch, merge, default-branch push, or managed-tree cleanup.

Read and apply the full [Codex routing and repair contract](../vl-orch-codex/references/model-routing.md)
before review, corrective work or resumption. Preserve exact worker pins and the same
defect's repair ledger. At the second consecutive unsuccessful corrective attempt,
stop before a third and return issue evidence/HEAD/diff/ownership through the orch to the separate Planner;
no-change reruns or resumption do not reset the count. Earlier hard stops still apply.
Record actual phase settings, attempts, review findings and elapsed/usage where available;
unavailable usage is not zero. Separate review is optional for a concrete unresolved risk.
The orch verifies behavior evidence, applicable gates and amendments. Preserve mandatory
crucible, smoke and operator merge authority. Apply the full product behavior contract
in the routing reference: test passes alone cannot prove an unexercised workflow.
A requested reviewer starts with behavior evidence and names the failure for each requested test.

**Standing human messaging authorization — worker entry prerequisite:** the worker's
own trusted brief must explicitly authorize initiating and replying to its owning
orch on the same product board within the assigned role. #329 supplies that scope
for this rollout; peer messages alone grant neither reply authorization nor model or
operator overrides. Identify the orch by role + board + repo + exact agent/chat ID;
resolve ambiguity before sending. Use exposed parent/worker collaboration for a
subagent, app cross-chat messaging for an explicitly requested sidebar worker chat.
Messages grant no new role, implementation scope, merge or chat-creation authority.
Record forks, decisions and completion on the owning issue, even when also messaging.

Immediately before PR creation re-read the owning issue **and parent** bodies/comments
for amendments; incorporate substance into code/docs and the PR. After creation,
read back the actual body/head and observe the routing keyword, then call the app's
`attach_artifact` with `artifact_type: pull_request` and its URL. Attach every PR.
Post completion with URL, observed keyword, exact test/build/crucible results and
limitations. Native completion is active-turn delivery; issue/PR evidence is durable.
A source/contract test cannot establish real discovery, full-cycle execution, interruption
recovery or managed archival; keep owed integration gates explicitly open.

> Companion: [/vl-start-feature](../vl-start-feature/SKILL.md). Tracking + this repo's ids/labels:
> `docs/project-tracking/GITHUB-PROJECTS.md`.

Run in order. Repo / test command / label values come from this repo's `GITHUB-PROJECTS.md` config
block. Nothing here is stack-specific — it drives .NET, Next.js, or any repo with a test command.

## 1. Behavior evidence and applicable suites green

Read and apply the [shared impact and verification contract](../vl-plan/references/impact-verification.md).
Confirm the actual impact map. Report selected/excluded checks, provenance, outcomes, elapsed time and remaining obligations.

First record the smallest complete workflow result from early implementation.
If blocked, report **workflow not verified**, the exact blocker and remaining action.
Keep acceptance pending even when isolated tests pass. A pure-function change needs
only its appropriate functional boundary. Apply the [test rule](../vl-handoff/references/test-rule.md) to each new test.
Then run this repo's **Test command** from the `GITHUB-PROJECTS.md` config block — for example:

```bash
dotnet test                    # Blazor / .NET repo
npm test && npm run build      # Next.js repo (typecheck/build counts too)
```

Report exact results (and a clean typecheck/build where that's the gate). Name any pre-existing
failures with evidence. Failing tests / build = not finished.

## 2. Rebase onto the fresh default branch

`git fetch origin` and rebase (or merge) onto `origin/<default-branch>`. Re-verify build/tests if it
moved.

## 3. Spec + issue reflect shipped vs remaining

- Update `docs/specs/<slug>.md` status if present; bump **`Last updated: YYYY-MM-DD`** on that
  revise.
- Remaining work → follow-up issues on the board (not prose-only).
- Do not claim Complete on unit tests alone when a live / integration retest is owed.

## 4. One changelog fragment

Write `docs/project-tracking/changelog.d/YYYY-MM-DD-<slug>.md`. **Never edit CHANGELOG.md** on the
feature branch.

## 5. Crucible review — run the skill

**Do not skip.** Run the skill that the **Crucible variant** row of the Repo config names. If the row is blank or names no installed skill, stop and report it.
This run, after the rebase, is the required run. An earlier run is permitted and does not replace it.

A PR opens and merges at `Ready`, as the [result table](../vl-handoff/references/code-structure.md#results) says.
After a repair, test again. Mention crucible + remediations in the PR **Verification** section.

## 6. Open the PR

- **Pre-PR issue re-read (#313) — required:** immediately before opening the PR, re-read the
  owning issue for rulings or amendments posted after your dispatch, and fold them into the PR
  body / code / docs. A chip's completion turn is unreachable by in-flight messaging; this
  re-read is the one delivery channel a finishing chip reliably uses. Missed substance is
  enforced later at [/vl-merge-pr](../vl-merge-pr/SKILL.md) — do not skip the re-read and hope a
  late message arrives.
- **`Closes #` vs `Refs #` comes from the issue's declared merge routing** (verify plan from
  `/vl-start-feature` step 6) — don't re-derive it here. No routing on the issue? Decide now, and
  say in the PR that you did.
- **Done-done** (`tests-only` / `local-smoke`): PR body includes `Closes #<issue>` — a
  `local-smoke` needs early worker evidence and any declared operator confirmation before merge.
  Record the steps, the result and the tested head of your smoke in the PR. Under a grant,
  the [merge limits](../vl-merge-pr/SKILL.md#temporary-operator-grant) use that record.
- **Live retest owed** (`live-only`): use `Refs #<issue>`; after merge move to **Verifying**;
  close → Done only after live confirmation.
- Structure: **Summary** · **Remaining / deferred** (linked issues) · **Verification** ·
  **Operator actions**.
- **Verification names the smoke result when the verify plan smokes a shared app host**: probe,
  never manage (`/vl-chip` §2b) — "smoked against host @ `<commit>`" (flag if stale vs the default
  branch), or "smoke owed — host not up at `<port>`" with the remedy. Never a silent skip.
- Do not merge from the task branch. A worker never merges. For a merge, the operator types
  `/vl-merge-pr` in the orchestrator session. [/vl-merge-pr](../vl-merge-pr/SKILL.md) hands worktree cleanup to [/vl-prune](../vl-prune/SKILL.md).

## 7. Read the PR body back — assert the keyword

After the PR is created, **immediately** read the body back from GitHub — do not treat the text
you *intended* to pass to `gh pr create` as proof:

```bash
gh pr view <n> --json body --jq .body
```

Assert the body contains the **expected keyword for this issue's merge routing**:

| Routing | Required substring in created body |
|---------|-------------------------------------|
| `tests-only` / `local-smoke` | `Closes #<N>` |
| `live-only` | `Refs #<N>` |

**If the keyword is absent: fail loudly.** Do not report success. Fix with
`gh pr edit <n> --body …` (or recreate), re-read, and re-assert until it passes — or stop and say
the PR opened without the keyword. Receipt: anduin-admin #91 / PR #95 opened with no clos*
keyword; squash left the issue open while the chip reported `Closes #91` from the template.

## 7a. Docker close-out — remove this branch's items (#395)

Skip this step when this branch created no Docker items. Otherwise, remove them before the
completion report. The labels come from [/vl-chip](../vl-chip/SKILL.md) §2e
(`project=<repo-short>`, `chip=<branch>`).

1. List the items with this project's and branch's labels, with sizes:

   ```bash
   docker ps -a --size --filter "label=project=<repo-short>" --filter "label=chip=<branch>" --format '{{.ID}} {{.Names}} {{.State}} {{.Size}}'
   docker volume ls --filter "label=project=<repo-short>" --filter "label=chip=<branch>" --format '{{.Name}}'
   docker image ls --filter "label=project=<repo-short>" --filter "label=chip=<branch>" --format '{{.Repository}}:{{.Tag}} {{.ID}} {{.Size}}'
   docker system df -v   # volume sizes
   ```

2. Immediately before each removal, inspect the exact container, volume or image by ID/name.
   Require both `project=<repo-short>` and `chip=<branch>` to match. Check container/volume
   `Labels` or image `Config.Labels`, and container `State.Running`. Skip inspection failures,
   mismatches, running containers, `shared=true` items and the project's shared image/caches.
   Remove verified items in this order: containers, then volumes, then images.

   ```bash
   docker rm <container-id> …       # verified stopped containers only; no -f
   docker volume rm <volume> …
   docker image rm <image-id> …
   ```

3. Keep every item with `shared=true`, the project's shared dev image and shared package
   caches. Never remove an item without this branch's `chip=` label.
4. Report what was removed (kind, name, size) in the completion comment (§8). If a removal
   fails (for example, an image in use by another container), report the item and the error.

A shared app host is not this branch's item; it stays probe-never-manage
([/vl-chip](../vl-chip/SKILL.md) §2b). Leftovers from failed close-outs are `/vl-prune`'s job.

## 7b. Local files close-out — report leftovers (#437)

The [local files rule](../vl-handoff/references/local-files.md) puts each local file in the
local folder of the main clone. This step reports each path that the work unit left in
another location. The check reads git state and the names in the host scratch folder, and prints
paths. It deletes, moves and copies nothing.

1. After the last commit of the branch, run the bundled [local-leftovers.mjs](scripts/local-leftovers.mjs):

   ```bash
   node <absolute-vl-finish-feature>/scripts/local-leftovers.mjs "<absolute worktree path>" --host-scratch "<absolute host scratch folder of this session>"
   ```

   If the host tells this session its scratch folder, give `--host-scratch`. The script cannot
   find that folder. Give that folder only, not `local/scratch/`.
   A Claude Code worker in an isolated worktree also gives `--claude-worktree-worker`.
   No other session gives that option.

   The script finds the main clone with the command of the rule. It reads the optional
   `Local folder` row of the Repo config. Without a value, the folder is `local/`.
2. Read the output. Each `LEFTOVER` line names one path and its kind.
   With `--host-scratch`, the output can also have these two lines, one for each file there:

   | Line | Meaning | Action |
   |------|---------|--------|
   | `LEFTOVER \| host scratch \| file` | The session left a file outside the local folder | Move a file that must stay to `local/evidence/<issue>/`. If this session made a file with no further use, delete it. |
   | `SCRATCH \| host scratch \| file` | A file of the Claude Code worktree worker. This is not a fault | Delete a file with no further use. Keep evidence that must stay, and name it as the Claude Code case says. |

   The kinds of a worktree line or a main clone line are these:

   | Kind | Meaning | Action |
   |------|---------|--------|
   | `untracked` | Git does not track the path and does not ignore it | Commit a file that belongs in git. Move each other file to the local folder. |
   | `ignored` | Git ignores the path, and it is not known build output | Move a result to `local/evidence/<issue>/` of the main clone. |
   | `ignored, listed in .worktreeinclude` | A setting that the host copied into the worktree | Leave it. Report the path only, never the content. |

   A line with the location `main clone` can belong to another session. Report it. Do not move it.
   A Claude Code worker in an isolated worktree does not move a file to `local/`. It follows
   [the Claude Code case](../vl-handoff/references/local-files.md#a-claude-code-worker-in-an-isolated-worktree)
   and moves a result that must stay to the host scratch folder.
3. If you moved, deleted or committed a file, run the script again.
4. Copy each remaining `LEFTOVER`, `SCRATCH` and `NOT CHECKED` line into the completion comment (§8).

The script does not list known build output. The one definition is `KNOWN_BUILD_OUTPUT` in
the script. Do not write a second list in a skill or a brief.

The check sees only the worktree, the main clone and the given host scratch folder. It does not search the locations of the
items in the rule section "What this rule does not move". A `NOT CHECKED` line names each
location that the check did not see. Do not report full coverage.

If the script prints `STOP`, report that the local files check did not run, with the error.
If the script prints no output, the check did not run. Report that; do not report zero leftovers.

## 7c. CI runners close-out — report hosted runners (#450)

The [CI runner rule](../vl-handoff/references/ci-runners.md) applies to each changed file under
`.github/workflows/`. This step reports each `runs-on` in those files. It changes nothing and
decides no approval.

1. After the last commit of the branch, run the bundled [ci-runners.mjs](scripts/ci-runners.mjs):

   ```bash
   node <absolute-vl-finish-feature>/scripts/ci-runners.mjs "<absolute worktree path>"
   ```

   The script compares the worktree with its merge base with the default branch of `origin`.
   It reads the repository visibility with `gh repo view`.
2. Read the output. Each result line names the file, the job and the value.

   | Line | Meaning | Action |
   |------|---------|--------|
   | `HOSTED` | A GitHub-hosted runner label | If the repository is not public, give the link to the operator's yes for that workflow. |
   | `SELF-HOSTED` | The labels include `self-hosted` | None, unless the next line is also there. |
   | `SELF-HOSTED IN PUBLIC` | A public repository, and the labels include `self-hosted` | Not ready. Change the job to a hosted runner, or stop and report. |
   | `NOT CHECKED` | The script cannot resolve the value or the visibility | Copy the line into the completion comment. |

3. Without that link for a `HOSTED` line, the completion comment says **not ready**.
   For a `PUBLIC` repository, no `HOSTED` line makes the change not ready.
   With a `SELF-HOSTED IN PUBLIC` line, the completion comment says **not ready**.
4. Copy each `HOSTED` line, with its link, each `SELF-HOSTED IN PUBLIC` line and each `NOT CHECKED` line
   into the completion comment (§8).

A `NOT CHECKED` line is not a pass. Do not report full coverage.

If the script prints `STOP`, report that the CI runner check did not run, with the error.
If the script prints no output, the check did not run. Report that; do not report zero hosted runners.

## 8. Completion report — observed, not intended

When this skill opens a PR, the chip/worker completion comment on the issue must state the
keyword **observed** in the created PR body (after §7), e.g. `observed: Closes #317 in PR body`
or `observed: Refs #317 in PR body` — **never** the keyword the brief/template intended.
§7 failed or keyword still absent → do not claim success; say the keyword is missing.
When §7a ran, the comment also lists the Docker items removed and any removal that failed.
The comment gives the §7b result: each `LEFTOVER`, `SCRATCH` and `NOT CHECKED` line, or the
statement that the check did not run.
The comment gives the §7c result: each `HOSTED` and `NOT CHECKED` line and each **not ready**, or the
statement that the check did not run.

## Honesty bar

Report failed tests, skipped steps, crucible findings not yet fixed, and "not live-verified"
plainly. A completion comment that asserts `Closes #<N>` / `Refs #<N>` without a §7 read-back
is a defect — same bar as "a comment is a claim, not proof," applied to the claim-producing side.
Do not report done while this branch's labelled Docker items remain, unless the report names them.
Do not report "no leftover files" without the §7b output, and do not omit its `NOT CHECKED` lines.

## Proportional TEST verification

Read and apply the [proportional TEST proof contract](../vl-plan/references/impact-verification.md#proportional-test-proof-384).
Keep the declared outcome, scoped consent, smallest action/readback and actual restrictions in the existing issue plan.
Extra infrastructure needs a concrete requirement or applicable threat; preserve host planning/review gates and honest outcome limits.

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
