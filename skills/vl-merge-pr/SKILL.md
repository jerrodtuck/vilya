---
name: vl-merge-pr
description: >-
  Operator-side PR merge flow — triage an open PR, confirm operator-owned smoke when
  owed, squash-merge, confirm the board moved, hand off worktree/branch cleanup to
  /vl-prune. Use when the user says "merge PR #N", "review and merge", "process the
  review queue". Pairs with
  /vl-finish-feature and /vl-prune.
codex-support: "codex-adapted"
codex-notes: "Codex orch verifies amendments/head/gates and preserves managed worktree lifecycle."
codex-invocation: "$vl-merge-pr"
codex-prerequisites: "Codex orch seat, operator merge authorization, GitHub and attachment tools."
---

# Merge PR (any stack)

## Shared communication

Read and apply the full [vl-adhd writing policy](../vl-adhd/SKILL.md) and
[vl-present presentation contract](../vl-present/SKILL.md) at entry. On Codex use
`$vl-adhd` / `$vl-present` when discovered; on Claude Code or Cursor use their
supported `/vl-adhd` / `/vl-present` invocation, or explicitly read/apply these
resolved sources. Identify an unknown host before choosing syntax. Apply them to
all authored prose, including complete briefs, ADRs, specs and PR evidence.
Preserve facts, uncertainty, options/costs, permissions and stop/verification gates.
Explicit formats and fixed output contracts win; presentation grants no new authority.


## Codex desktop merge adapter

Only the `vl-orch-codex` seat may run this path, with operator merge authorization;
architect, router, planner and workers decline. Use `$vl-merge-pr` or read/apply
source. Apply shared squash policy, triage, routing, reviewed-head checks and board
verification below. Attach the reviewed PR with `attach_artifact`. Independently
read owning issue and parent amendments, actual PR body/head and gates. A worker
message is a claim. Missing substantive behavior/docs require a follow-up commit;
an attributed squash note is only for record corrections, never a substitute for code.
Verify the sidebar-grouping amendment independently: exact repo-prefixed section,
reuse/no duplicate, all created workers grouped, project association preserved and
unrelated chats retained; tool failures remain reported, not silently waived.

For owed checkout checks prefer an existing suitable managed attachment; otherwise
use the Codex worktree path in [vl-start-feature](../vl-start-feature/SKILL.md) with
an explicit reviewed ref. Do not use §2's bare-git throwaway creation/removal for a
managed tree. Verify the early worker workflow evidence before acceptance.
Source/packaging checks cannot substitute for product behavior. If runtime is blocked,
record workflow not verified, the exact blocker and remaining obligation.
Separate Codex review is optional for a concrete unresolved risk, not a default phase.
A requested reviewer starts with behavior evidence and identifies each proposed test's distinct failure.
Tests-only requires automation at the appropriate functional boundary and needs no invented smoke;
any additional local-smoke confirmation remains operator-owned
unless requested, and live-only remains Refs → Verifying until actual confirmation.
After merge, target the main clone explicitly for all commands; verify its default
branch/status without resetting work. The app does not promise a current-chat move
API: never borrow Cursor `move_agent_to_root`. If UI attachment cannot return, report
it and keep all subsequent orch operations explicitly rooted at main. Cleanup is
[vl-prune Codex archival](../vl-prune/SKILL.md#codex-managed-worktree-path), not §5's
legacy removal/kill advice. Sidebar chat archival does not archive a worktree.

> Companion: [/vl-finish-feature](../vl-finish-feature/SKILL.md) opens PRs;
> [/vl-prune](../vl-prune/SKILL.md) cleans Cursor + Claude (chip `claude/*` and daytime
> `feat|fix|docs/*`) worktrees after squash. This skill is the operator's side of the
> handshake — **nothing merges without the operator's turn**, with two exceptions: a valid
> [standing merge authorization](#standing-merge-authorization) that the operator recorded
> in advance for a `tests-only` PR, and a current
> [temporary operator grant](#temporary-operator-grant) that the operator gave in the
> orch's own chat for a PR of any merge routing. Repo / test command / default branch come from
> this repo's `docs/project-tracking/GITHUB-PROJECTS.md` config block.
> [/vl-adhd](../vl-adhd/SKILL.md) (shared writing policy — load it).

## Seat check — read before §0

`/vl-merge-pr` is **orchestrator-only**. If this session is seated as `/vl-arch`, `/vl-plan`,
`/vl-ask`, or any seat that is not `/vl-orch-cursor` / `/vl-orch-claude` / `$vl-orch-codex`, **decline** — one line:
"merge-pr is orch-owned; run it from the `/vl-orch-cursor` / `/vl-orch-claude` / `$vl-orch-codex` session" — and
stop. Do not triage, smoke, or merge from here. This file's steps below do not outrank the
seat's Never list just because they're written down (the #306 failure: a `/vl-arch` session ran
`/vl-merge-pr` and `/vl-prune --apply` because this skill's body read like license to proceed).

## 0. Policy — squash, always

One issue = one branch = one PR = **one commit on the default branch**. Squash-merge every PR:

- The default branch's history reads like the changelog — one commit per issue, `(#PR)` suffix,
  and the PR body (with its `Closes #issue`) rides into the commit message.
- Branch WIP commits ("fix typo", "crucible remediations", agent checkpoints) are noise; the PR
  preserves them if you ever need the archaeology.
- Revert = revert one commit.

A **merge commit** is justified only when the branch's commit-by-commit history is itself the
deliverable — which this model avoids by design (epics fan out into per-sub-issue PRs). Never
rebase-merge: it multiplies commits on the default branch without adding the PR back-reference.

One-time repo setting (do once per repo, then `gh pr merge --squash` is the only path):

```bash
gh api -X PATCH repos/<owner>/<repo> \
  -F allow_squash_merge=true -F allow_merge_commit=false -F allow_rebase_merge=false \
  -F delete_branch_on_merge=true \
  -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY
```

## 1. Triage before you checkout

Most PRs from this loop don't need a local checkout — the PR body already carries the evidence.

```bash
gh pr view <n> --repo <owner>/<repo> --json title,body,isDraft,mergeable,mergeStateStatus,statusCheckRollup,headRefName,headRefOid
gh pr diff <n> --repo <owner>/<repo> --name-only     # full diff only if the file list warrants it
```

Capture `headRefOid` (reviewed head). Pre-merge `mergeable` / `mergeStateStatus` (REST:
`mergeable_state`) — including **clean** — are **advisory**; see §3. Read the body's
**Verification** (exact test counts + crucible merge-readiness signal) and **Operator
actions** sections.

**Close-keyword check (pre-merge warn):** the triage fetch already has `body`. For the
issue's expected close path — done-done (`tests-only` / `local-smoke`): a GitHub
auto-close form (`clos*` / `fix*` / `resolv*` + `#<N>`, this loop writes `Closes #<N>`);
live-only: `Refs #<N>` — **warn before squash** if the body lacks it. Do not merge until
the body is fixed (`gh pr edit`) or the operator explicitly overrides. Receipt:
anduin-admin #91 / PR #95 — body had no keyword; squash left the issue open.

**Post-dispatch corrections — merge-gate enforcement (#313):** a chip's completion turn
is **unreachable** by design — messages queued behind the final turn never land. Any
correction, ruling, or stand-down issued **after dispatch** is a **merge-gate enforcement
item**, never a chip-messaging item. Send-to-chip / `send_message` after dispatch is
**best-effort only** and must **never** be load-bearing. At this gate:

1. Scan the owning issue for post-dispatch rulings, amendments, or stand-downs.
2. Verify the **substance** reached the PR body / code / docs (chip re-read before PR is
   the reliable chip-side channel — [/vl-chip](../vl-chip/SKILL.md) §2 / [/vl-finish-feature](../vl-finish-feature/SKILL.md) §6).
3. If substance is **absent** and the chip is done: either carry it into the squash commit
   message as an **attributed note** (who ruled, what, when — durable record), **or** hold
   the merge for a follow-up commit. Do not merge pretending the message delivered.

Receipt: anduin-analytics 2026-07-24/25 — amendment missed completion report; in-flight
ruling only landed via issue re-read / squash note; stand-down queued behind final turn →
unwanted follow-up PR.

Then pick the depth:

- **Merge on review alone** — CI green, crucible signal `Ready`, small or mechanical diff, no
  operator actions owed.
- **Local checkout owed** — checks red/absent for the touched path, Operator actions ask for it,
  a PR touching anything beyond its slice, or the diff smells.
- **Manual test owed** — the issue's verify plan declared `local-smoke`, or a UI/behavioral
  change has thin automated coverage. The routing was decided at kickoff (`/vl-start-feature`
  step 6) — read it off the issue; re-derive only if it's missing, and say so. Where it runs:
  - Runnable **locally from the branch** (launch the app, click the affected flow) → do it
    **pre-merge** (step 2); the PR keeps `Closes #` and merges done-done.
  - Only against the **live / deployed system** (hardware, brokers, a real CygNet, production
    data) → don't fake it locally. Merge with `Refs #`, move the issue to **Verifying**, and
    close it after the live confirmation. That's what the state is for.

## 2. Smoke + checkout (when owed)

### Default — operator-owned smoke

Daytime flow: the **operator** already smoked in the feature worktree (Explorer, local
`dotnet` / `npm run dev`, click-path from the issue). Before merge:

1. Confirm with the operator that smoke already happened (or that routing is `tests-only` /
   merge-on-review and no smoke is owed).
2. **Do not** launch the app, prep a throwaway worktree for clicking, or drive a browser
   unless they explicitly ask.

### Optional — agent-prepped smoke (only when asked)

Use when the operator requests it (unfamiliar PR, `local-smoke` they have not
run yet, "set me up"):

Fastest when your main clone is clean:

```bash
gh pr checkout <n>            # then run the repo's Test command
```

**Isolated (default in the one-issue-one-worktree model)** — a throwaway worktree leaves every
in-flight branch untouched, and `pull/<n>/head` works even for fork PRs.
Put it in the worktree folder of the host, never next to the repository:

| Host | Folder of the checkout |
|------|------------------------|
| Claude Code | `<main-clone>/.claude/worktrees/pr-<n>` |
| Cursor | `%USERPROFILE%\.cursor\worktrees\<repo>\pr-<n>` |
| Codex | A managed worktree. There is no folder rule. |

On Codex, create the managed worktree at the ref `pr-<n>`. Do not run `git worktree add`.

```bash
git fetch origin pull/<n>/head:pr-<n>
git worktree add "<folder>" pr-<n>      # <folder>: the folder of this host in the table
# install deps first if the stack needs it — a fresh worktree has none
# (`npm ci` for Node; `dotnet test` restores automatically)
# then run the Test command from GITHUB-PROJECTS.md inside <folder>
git worktree remove "<folder>" && git branch -D pr-<n>
```

Report exact counts, same bar as `/vl-finish-feature` step 1.

**Manual smoke prep:** launch the app from that same worktree using the **Manual smoke**
entry in `GITHUB-PROJECTS.md`, then hand the operator the click-path — which screen, which
action, what correct looks like — derived from the issue's verify plan and the PR's
Verification section. The agent preps the environment and the checklist; **the operator does
the clicking.** Hold the merge until they call it good.

Throwaway `pr-<n>` trees are removed in this step when you created them. If one stays,
[/vl-prune](../vl-prune/SKILL.md) removes it after PR `<n>` is merged or closed. The **feature**
worktree from `/vl-start-feature` is **not** deleted here — that is [/vl-prune](../vl-prune/SKILL.md).

## 3. Conflicts / stale branch — mergeable is advisory

Pre-merge `mergeable` / `mergeable_state` (GraphQL `mergeStateStatus`) — including **clean** —
are **advisory**. A neighbor PR can land after triage; GitHub may still show clean until the
merge call returns **405** / "Pull Request is not mergeable" / has conflicts. The **merge API
response** is the truthy check — do not trust a stale clean.

Send back through `/vl-finish-feature` step 2 (rebase + re-verify on the feature branch), then
re-triage here, when:

- triage shows `CONFLICTING` / dirty, **or**
- the default branch moved under a PR whose tests matter, **or**
- the merge attempt (CLI or REST) fails with conflicts / 405.

Do not resolve conflicts inside the merge step.

## 4. Merge

Squash-always (§0). Merge only with checks green — or say which check you're waiving and why.
**Do not pass `--delete-branch`.** Remote tip removal is `delete_branch_on_merge` (§0); local
branch **and** worktree are `/vl-prune` (§5). That split stops merge-pr from deleting a branch
still checked out in a chip worktree (the "Permission denied" leftover that looks like
merge-pr is pruning).

### 4a. When to use REST (§4c)

```bash
gh api rate_limit --jq '.resources.graphql.remaining'
```

Use §4c when **either**:

- `graphql.remaining == 0` (or `gh pr merge` fails on a GraphQL / API rate error) — prefer REST
  even if `gh pr merge` might still attempt GraphQL; or
- you want the **`sha=` pin** (merges exactly the reviewed head) — REST is the preferred path
  for that upgrade, quota healthy or not.

Companion quota doctrine: board Status edits are best-effort when GraphQL is dead
(`GITHUB-PROJECTS.md` / #233).

### 4b. Default — `gh pr merge` (GraphQL available, pin not required)

```bash
gh pr merge <n> --repo <owner>/<repo> --squash
```

Squash commit title = PR title `(#n)`; body = PR body, so `Closes #issue` auto-closes on merge.
If this returns conflicts / 405 → §3 (not a force-merge).

### 4c. REST squash path (quota outage or sha pin)

Triage via REST, then `PUT .../merge` with **required** `sha=` of that reviewed head. If the
tip moved after review, the API rejects instead of squash-merging an unreviewed SHA. (`gh api
--jq` only — no extra `jq` binary.)

**Triage (advisory fields + reviewed head):**

```bash
gh api repos/<owner>/<repo>/pulls/<n> \
  --jq '{title, mergeable, mergeable_state, sha: .head.sha, headRefName: .head.ref}'
```

**Merge (squash + sha pin):**

```bash
SHA=$(gh api repos/<owner>/<repo>/pulls/<n> --jq .head.sha)
TITLE=$(gh api repos/<owner>/<repo>/pulls/<n> --jq .title)
# commit_message = full PR body (Closes # rides with it); pass via --input when the body
# has newlines that break -f on your shell
gh api -X PUT repos/<owner>/<repo>/pulls/<n>/merge \
  -f merge_method=squash \
  -f "commit_title=${TITLE} (#<n>)" \
  -f "commit_message=$(gh api repos/<owner>/<repo>/pulls/<n> --jq .body)" \
  -f "sha=${SHA}"
```

- `merge_method=squash` only — same policy as §0 / §4b.
- **`sha=` is required** on this path (use the `SHA` captured from the tip you reviewed).
- On 405 / conflicts → §3 (`/vl-finish-feature` rebase), not a retry without rebase.

## 5. Return to main clone, then board + prune handoff

**Returning is mandatory, not optional.** The moment squash-merge (§4) succeeds, check whether
this session's workspace/cwd is the repo's **main clone**. If it is not — you are still sitting
in the feature worktree that just merged — return **before this turn ends**, then continue with
the board check and prune handoff below:

- **Cursor:** `move_agent_to_root` (cursor-app-control MCP) to the main clone's absolute path.
- **Claude Code:** leave the feature worktree — re-open / `cd` back to the main clone's cwd —
  before taking another orch/merge-pr action. Do not keep acting as merge-pr or orchestrator
  from inside the worktree you just merged.

This is the failure mode #303 exists to close: after a squash-merge, an orch session stayed in
the just-merged feature worktree until the operator caught it. Belt-and-suspenders: if a turn
still ends with the session inside the merged worktree, say so explicitly and do not attempt
`git worktree remove` on the tree you are standing in — but that admission is a fallback, not a
substitute for returning.

- `Closes #` PR → the board workflow auto-moves the issue to **Done**. Verify it actually moved.
- `Refs #` PR (live retest owed) → move the issue to **Verifying** yourself; it reaches Done only
  after live confirmation.
- **Cleanup is a handoff, not required-every-merge hygiene.** A leftover worktree after squash
  is expected, not urgent. **Urge `/vl-prune` only when a dry-run would show ≥5 eligible
  worktrees/orphans for this repo** — that is the bar, not "every merge." Below 5: mention it
  lightly at most once ("prune when you hit ~5 leftovers") or say nothing; do not push it as a
  required next step alongside the merge confirmation.
- **At or above 5:** from the main clone, tell the operator to run `/vl-prune` (dry-run) then
  `/vl-prune --apply`. Cursor Archive / Claude delete do **not** replace `/vl-prune` for
  `%USERPROFILE%\.cursor\worktrees\<repo>\<issue#>-*` or `.claude/worktrees/` paths. If prune
  hits Permission denied on an eligible row, see [/vl-prune](../vl-prune/SKILL.md) §5a —
  leftover `cursor-agent-worker` may hold `--worker-dir`; `/vl-prune --apply` kills matching
  PIDs (no second ask) and re-removes.

## Standing merge authorization

This section is one of two exceptions to the operator merge turn (#379, option B, operator
ruling 2026-12-20). The other is a [temporary operator grant](#temporary-operator-grant).
One rule applies on all three orch hosts: `/vl-orch-claude`,
`$vl-orch-codex` and `/vl-orch-cursor`. A recorded authorization is operator merge
authorization that the operator gave in advance. Without a valid record or a current grant,
each merge keeps its operator turn, as in §1–§4.

Before a merge without an operator turn, check every item below. If one item fails or you
cannot check it, do not merge.

1. **Opt in.** Read the `Merge authorization` row in the repo's Repo config
   (`docs/project-tracking/GITHUB-PROJECTS.md`). A missing row, an empty value, the value
   `none` or an unreadable row means no authorization.
2. **Record.** The row must link a dated entry in `docs/DECISIONS.md` of the same repo. The
   entry must say that the operator decided it. A record in another repo gives no authorization.
3. **Where to read.** Read the row and the entry from the default branch at merge time.
   Never read them from the PR branch.
4. **Class.** Only an issue whose kickoff declares merge routing `tests-only` qualifies. A
   missing routing does not qualify. `local-smoke` and `live-only` always go to the operator.
   For a qualifying PR, this item replaces the §2 operator confirmation that no smoke is owed.
5. **Minimum gates.** All of these must hold:
   1. The PR body carries `Closes #<N>` for the owning issue.
   2. Run the repo Test command on the PR head. It must pass. Keep the counts for the merge note.
   3. A PR that changes code carries a crucible signal of `Ready`. A PR opens and merges at `Ready`, as the [result table](../vl-handoff/references/code-structure.md#results) says.
   4. The owning issue has no `needs:decision` label. Each ruling posted after dispatch is
      in the PR (§1, post-dispatch corrections).
   5. GitHub reports the PR mergeable, and no check is red. A check that has not finished
      cannot be checked (item 11).
   6. The PR does not change `docs/DECISIONS.md`, unless an architect ruling on the owning
      issue covers that change.
6. **Add, never remove.** A repo record can add a gate or a protected path. It cannot remove
   or weaken a gate in item 5.
7. **Never qualifies.** A PR that changes the `Merge authorization` row, the authorizing
   record or the text of this skill never qualifies.
8. **Who.** Only the orch seat merges under this rule. The architect, the
   Planner and workers never merge under it.
9. **Pin and note.** Merge with the REST path in §4c, with `sha=` of the tested head. Then
   post a merge note on the owning issue. The note names the record and gives the test counts.
10. **Revoke.** The operator revokes by removing the row, or with the comment that the record
    names. Check both before each merge. A revocation applies to the next merge.
11. **Fail closed.** If one item fails or you cannot check it, do not merge. Tell the operator
    which item failed. The normal operator turn applies.

| Scenario | Required result |
| --- | --- |
| No row, empty value or `none` | Operator turn |
| Row present, record missing or in another repo | Operator turn |
| Routing `local-smoke`, `live-only` or missing | Operator turn |
| PR changes the row, the record or the merge skill text | Operator turn |
| A gate fails or cannot be checked | Operator turn |
| Row and record valid, routing `tests-only`, all gates hold | Orch merges the pinned head and posts the merge note |
| Operator revoked | Operator turn |

Merge note shape (on the owning issue, after the §4c merge returns success):

```text
Merged PR #<n> under standing merge authorization: <record link> (row read from <default branch> at <sha>).
Tested head <sha>; routing tests-only; Test command <command>: <counts>; crucible Ready.
```

The §5 return, board check and prune handoff still apply after the merge.

## Temporary operator grant

This section is the second exception to the operator merge turn (#422; timed grant #451;
each merge routing #475, operator words 2027-01-01). The grant rule is one shared file,
[operator grant](../vl-orch-codex/references/operator-grant.md). It holds the source, the
parts, the time, the end, the record, the identity check, the decisions and the report.
Read it in full. This section holds only the merge limits of a grant.

Before a merge under a grant, check every item below. If one item fails or you cannot
check it, do not merge.

1. **Grant.** A current grant under the shared file must name the merge part. Do each
   check of that file before the merge.
2. **One PR is different.** A go that names one PR is the normal operator turn. This
   section does not limit it.
3. **Class.** A PR of each merge routing qualifies. The class limit of the standing
   authorization does not apply to a grant. For a covered PR, this table replaces the
   operator smoke and the operator confirmation of §1 and §2.

   | Merge routing | Needed before the merge, with the gates of item 4 | PR keyword | After the merge |
   | --- | --- | --- | --- |
   | `tests-only` | Nothing more. | `Closes #<N>` | Done. |
   | `local-smoke` | The smoke that the builder ran on its own stack. The PR records the steps, the result and the tested head. The result is a pass. | `Closes #<N>` | Done. The operator looks at the change after the merge. |
   | `live-only` | Nothing more. The live check is after the merge. | `Refs #<N>` | Move the issue to Verifying. It goes to Done only after the live check. |
   | Missing | The orch finds the routing from the issue and the diff, and records it on the issue. Then the row of that routing applies. If the routing is not clear, use the `live-only` row. | As that row | As that row |

   The smoke must be from the pinned head, or from an earlier head with the same product
   source. An absent or failed smoke goes to the operator.
4. **Gates.** All gates in item 5 (Minimum gates) of
   [Standing merge authorization](#standing-merge-authorization) must hold. Use that list.
   This section keeps no second copy of it. One gate is different: the keyword of item 3
   replaces the close keyword of that list.
5. **Never covered.** Lab or host work is never covered. Lab or host work runs on or changes
   a lab VM or the host computer. It also includes code or instructions that control a lab VM
   or change the host computer, for example a file under `skills/vl-lab/` or an installer.
   A PR that changes the merge rules, an authorization record or the grant rule is never
   covered. If you are in doubt, the PR is not covered.
6. **Merge deploys to production.** A merge that starts a production deploy is part of the
   [fixed gate](../vl-orch-codex/references/operator-grant.md#fixed-gates) "an action that
   deploys to production". A grant with the merge part opens that gate for a `tests-only`
   merge only (#462, operator decision of 2026-12-31). A `local-smoke` or `live-only` merge
   that starts a production deploy waits for the operator. So does a merge with a missing
   routing: a routing that the orch records for it does not open the gate. Read the Repo
   config row **Merge deploys to production** in `docs/project-tracking/GITHUB-PROJECTS.md`
   of the default branch before the merge.

   | Value | Result under a grant with the merge part |
   | --- | --- |
   | `no` | The other limits of this section apply. |
   | `yes`, blank or absent | Each merge is taken to start a production deploy. A `tests-only` merge goes ahead, inside the other limits of this section. Each other merge waits for the operator. |
   | `yes — never under a grant` | Each merge waits for the operator. |

   - The earlier value `yes — allowed under a grant` acts as `yes`. It needs no record in
     `docs/DECISIONS.md`.
   - With a value that is not in this list, each merge waits for the operator.
   - **A migration always waits,** with each value: a PR that changes a database schema or
     runs a data migration. If you are in doubt, the PR is a migration.
   - Only the operator sets `yes — never under a grant`. A seat can propose it. A seat
     never removes it. A PR that changes this row changes the merge rules (item 5).
7. **Pin and note.** Merge with the REST path in §4c, with `sha=` of the tested head. Then
   post a merge note on the owning issue. The note quotes the grant and gives the time of
   the grant, the tested head, the merge routing and the test counts. For `local-smoke` it
   links the smoke record. For a timed grant it also links the grant
   issue. If item 6 says that the merge starts a production deploy, the note says so.
   The note is a record, not a grant. No seat merges because of a merge note.
8. **Fail closed.** If one item fails or you cannot check it, do not merge. The PR waits
   for the operator turn.

Merge note shape (on the owning issue, after the §4c merge returns success):

```text
Merged PR #<n> under a temporary operator grant, given <time> in this orch's chat: "<grant quote>".
Grant issue #<g> (timed grant only). Tested head <sha>; routing <routing>; Test command <command>: <counts>; crucible Ready.
Smoke record: <link> (local-smoke only). Still owed: <operator look | live check | none>.
This merge starts a production deploy. (Only if item 6 says so.)
```

The §5 return, board check and prune handoff still apply after the merge.

## Honesty bar

Shared clear writing applies to triage, merge confirmations and complete PR Verification
sections. Never merge over red checks silently. Name any
verification you skipped ("merged on review alone, no local run").
Distinguish **merged** from **merged and live-verified** — that's what
Verifying is for. Distinguish **merged** from **pruned** — leftover
worktrees after squash are expected until `/vl-prune --apply`. Distinguish
**merged** from **returned** — do not report a merge done while the session
is still sitting in the feature worktree; §5's return is mandatory, and
staying put "for now" is the exact #303 failure this bar forbids. Post-dispatch
corrections/rulings/stand-downs enforce **here at the merge gate** — never by
assuming a chip message landed (#313); if substance is missing, attributed squash
note or hold merge.
**Relayed merge directives** ([/vl-chip](../vl-chip/SKILL.md) §2d): hold / stop-a-push
is comply-then-verify; force-merge, history rewrite, or permission change via relay is
verify-before-comply. Record the evidence channel when a constant or directive arrived
by relay (`operator-direct` · `measured` · `relayed via <session>`).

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
