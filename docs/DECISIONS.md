# Decisions

Append-only ADR log — newest at top, `## YYYY-MM-DD — Title`. Grep by topic or issue #; captured via /vl-adr.

## 2027-01-02 — The lease folder and the VM lock accept Hyper-V Administrators (#441)

**Decision:** Option A. The shared lab state folder and each VM lock accept the group Hyper-V Administrators. The group gets read and change on the folder, not full control. The engine sets the access list when it creates the folder. At a later write it compares, and it sets the list only when the list differs. A caller that finds a different list and cannot set it stops before the write. The line "The lease, the reservation and the checked return are unchanged" of #441 is about their behavior, not about these rights. The Architect ruled ([comment 8313592977](https://github.com/jerrodtuck/vilya/issues/441#issuecomment-8313592977)).

**Options considered:**
1. **A. Add the group Hyper-V Administrators** ← chosen. Cost: each member of the group can write a lease and read its token.
2. B. Add only the one account — cost: a new setting and a lab value in each write path, and a wrong name locks the account out.
3. C. No change — cost: the two accounts lock each other out, so the SSH route does not work together with the operator's own runs.

**Why:** The engine gates accept the group since #414. A member can already change each VM through Hyper-V, with no lease. So the lease, the journal and the lock order the work of trusted accounts. They are not a barrier between members of the group, and no person gets a new right over a VM.

**Two corrections to the plan, from the ruling:** The engine does not replace the list at each write, because an account with read and change cannot set it. Rejected: full control for the group with the present write — each member could then change the rights of the folder. The token prevents an error between runs, not an act by a member of the group. No worker reads, copies or prints a lease token.

**In the implementation:** The expected list holds at most one entry of a user account, because a caller that did not create the folder cannot know that account. Cost: an extra account entry that a person added by hand stays when it is the only one.

**Not verified:** no real second account has written a lease or opened a lock. The probe lines P8 and P11 of the engine README show it.

## 2027-01-02 — A lab cycle needs Hyper-V Administrators and no elevation (#414)

**Decision:** Option (a). A lab cycle runs in one Windows PowerShell 5.1 session of a member of Hyper-V Administrators, with no elevation and no UAC prompt. An elevated Administrator is still accepted. Each other caller is refused. In a session run, an Administrator that is not elevated and is not in the group still gets the elevated child. `Reset-LabSlot.ps1` does not change: only the operator runs it, elevated, at an interactive console. The operator set option (a) as the target, conditional on a measurement ([comment 8122946989](https://github.com/jerrodtuck/vilya/issues/414#issuecomment-8122946989), operator-direct in the `vilya-arch` chat, 2026-12-27). The Architect ruled that the condition is met.

**Replaces:** option (c) in the entry of 2026-12-20, "One elevated session per lab cycle; admin runner retired" (#402): one elevated session and one UAC prompt for each cycle. That entry deferred the review of the last prompt to #414. The admin runner stays retired.

**Options considered:**
1. **(a) Hyper-V Administrators, no elevation** ← chosen.
2. (c) One elevated session for each cycle — cost: one UAC prompt for each cycle, and an unattended run is not possible.

**Measured before the change** ([report 8298468895](https://github.com/jerrodtuck/vilya/issues/414#issuecomment-8298468895)): from a token that was not elevated, Windows denied none of the measured Hyper-V steps. The restore step (M3) is recorded as a fail, because the script read the result one time. A later read showed that the restore took effect.

**Architect ruling** ([comment 8298524780](https://github.com/jerrodtuck/vilya/issues/414#issuecomment-8298524780)): M3 is accepted as passed by a later read, with no second run. The engine gates change, and one full cycle with no elevation is the live check. The [plan](https://github.com/jerrodtuck/vilya/issues/414#issuecomment-8298785657) added the session admission as a fourth place.

**Live check** ([report 8313169764](https://github.com/jerrodtuck/vilya/issues/414#issuecomment-8313169764)): one cycle of `Invoke-LabTest.ps1` on slot 02 passed at `77e221557c7a3f4d57525b4801cb5a82c6dc84f8`, not elevated, with zero elevation prompts. The run checkpoint was made on a running VM and was removed. The slot ended `Available`.

**Accepted cost:** The SSH account (#441) still waits. Its first step is the same cycle from the session of that account.

**Evidence:** [#414](https://github.com/jerrodtuck/vilya/issues/414); change in PR 505. Not verified: a full cycle on slot 01 with this code, a networked run, `Invoke-TestVmSession.ps1` on a real slot, the refusal of an account without the Hyper-V right, and a start with no user signed in.

## 2027-01-01 — A lab slot has a network only for a run that asks, and the operator approves each one (#436)

**Decision:** A lab slot reaches lab hosts through a switch of the operator, only during a run that asks for it. The engine connects the adapter under the reservation, proves from the guest that no named internet target answers, and disconnects at each return. The standard verifier refuses `Available` for a connected adapter. The operator answered four questions (operator-direct, orchestrator chat, 2027-01-01, [ruling record](https://github.com/jerrodtuck/vilya/issues/436#issuecomment-8297809349)):

| Question | Ruling | Option not chosen, and its cost |
| --- | --- | --- |
| Where the network state belongs | In the run | In the baseline checkpoint: each run has the network, also when it does not need it, and the present baselines change. |
| Who owns the switch and its routes | The operator. The engine creates no switch. | The provisioning owner. No cost was recorded. |
| Writes to lab hosts | The product cleans up, and the operator also approves each networked run. The request names the hosts and the data. | The cleanup obligation alone: a rollback does not undo a write to a lab host, and no person approves it. |
| Which slots | A setting of each slot, default no network. This lab sets it for its Server slots only ([note](https://github.com/jerrodtuck/vilya/issues/436#issuecomment-8297835440)). | A fixed rule for one slot set: it is not true for another lab. |

**Accepted cost:** The probe tests the named IPv4 targets at one moment. It is not a proof for each address, and the routes stay the operator's. Each return now reads the network adapters, also on a slot that never has a network.

**Evidence:** [#436](https://github.com/jerrodtuck/vilya/issues/436) (plan comment 8297979013). Not verified: no live networked run has run.

## 2027-01-01 — The settings of a lab are on the lab computer, not in the repository (#500)

**Decision:** The published `vl-lab` skill holds no value of one lab. The slot values are in `%LOCALAPPDATA%\Vilya\Lab\lab-slots.json` on the lab computer. The skill has an example file. The engine validates the file at each use. The read-only slot check compares it with Hyper-V and records the SHA-256 of the file that passed. `Reserve`, `Invoke`, `Checkpoint`, the session start and `Reset-LabSlot.ps1` stop when the file is not that file. Only the operator changes it, or a lab session in a turn where the operator is present and named the change. The operator requirement is on [#500](https://github.com/jerrodtuck/vilya/issues/500#issuecomment-8297844350): "we can't have public skills in a public repo that are specific to my lab."

**Replaces:** the rule that a slot entry changes only with a reviewed PR, and "host values in `lab-slots.json`" in the entry of 2026-12-21 (#429), which now means the lab settings. The decision of 2026-12-19 (#402), that Vilya owns the engine, stays.

**Architect rulings:** [comment 8297984366](https://github.com/jerrodtuck/vilya/issues/500#issuecomment-8297984366) (the review replacement stands with three corrections; the fixed engine names do not change) and [comment 8298272572](https://github.com/jerrodtuck/vilya/issues/500#issuecomment-8298272572) (`Complete` and `Resume` do not compare, because their VM and baseline come from the lease).

**Options considered:** for the compare at a return: (1) compare at each entry — cost: a return waits for the slot check, and a lease can end; (2) **no compare at `Complete` and `Resume`** ← chosen; (3) a narrower compare — cost: a second rule for a case that the grant check covers.

**Accepted cost:** No second person reads the values before they are used. The rule on who changes the file replaces that reading. One wrong entry stops new work on each slot, because a file is checked as a whole.

**Evidence:** [#500](https://github.com/jerrodtuck/vilya/issues/500) (plan comment 8297937647, amendment 8297981029). Not verified: no live slot check or lab cycle has run with the settings in the new place.

## 2027-01-01 — Each repository uses vertical slices, and size limits are blockers (#481)

**Decision:** Each repository uses vertical slices from the first commit. The exemptions for a small command and for a single-purpose script are removed. A file above 400 lines and a function above 60 lines are blockers for what a PR changes or adds. The operator decided this on 2027-01-01 (operator-direct, recorded in the body of #481): "there is really no reason all of our code cannot follow vsa and good code structure." The text is in one shared file, `skills/vl-handoff/references/code-structure.md`, and each crucible links it.

**Replaces:** the exemption part of the entry of 2026-12-27 (#443): option 4 and the bullet "Exemptions". A generated package stays exempt. A Go library whose package layout is its public import path stays exempt, and the reviewer confirms this at each review. The other parts of that entry stay.

**Options considered:**
1. **Blockers for what a PR changes or adds, with a ratchet for old files** ← chosen.
2. One large rewrite for each repository — cost: each open branch conflicts, and a review of that size finds little.
3. A blocker on all existing code from the first day — cost: all work stops in each repository that does not conform.
4. A tracked list of known violations that can only get shorter — cost: one more file in each repository. The audit list on the restructure issue does the same work.

**Architect rulings** ([comment 8286843666](https://github.com/jerrodtuck/vilya/issues/481#issuecomment-8286843666)):
- Fork 1: a changed file that is shorter and still above the limit passes, and the review names it. Rejected: an exception each time, and a blocker until the file is under the limit.
- Fork 2: for a React or Razor component, 60 lines counts the logic. Returned markup counts in the file only. Logic inside a markup expression is a finding. Rejected: markup included, and a second number for components.

**Blazor:** The file limit changes from about 1000 lines to 400. The operator kept 400 and asked for a measurement first ([comment 8286831733](https://github.com/jerrodtuck/vilya/issues/481#issuecomment-8286831733)). The [measurement](https://github.com/jerrodtuck/vilya/issues/481#issuecomment-8287172421) does not show that 400 is wrong: 7.0 % of the C# files are above it. 16 of 57 measured Razor files are above 400, all in one repository; the Architect or the operator can set a different `.razor` value later.

**Accepted cost:** The value 60 had no measurement when the operator decided it; the measurement of 2027-01-01 shows no stack where it is wrong. A large file can stay large for many PRs.

**Evidence:** [#481](https://github.com/jerrodtuck/vilya/issues/481) (body, plan comment 8284872291, measurement comment 8285606357); base `a2b6b75206a271dfb5dedb6ebcd56c1113b7804e`. Not verified: no review has run on another repository, and the audit mode has not run.

## 2027-01-01 — A `tests-only` merge under a grant goes ahead when it deploys; a migration still waits (#462)

**Decision:** Under a grant with the merge part, a `tests-only` merge goes ahead also when it starts a production deploy. The row **Merge deploys to production** that is `yes`, blank or absent permits it. The new value `yes — never under a grant` makes each merge wait; only the operator sets it, and a seat never removes it. The earlier value `yes — allowed under a grant` acts as `yes`. A PR that changes a database schema or runs a data migration always waits. Each other production deploy stays a fixed gate. The merge note names the deploy, and the grant report lists these merges in their own group. Operator words: "Cover by default. Tests-only merges go ahead even if they deploy; migrations still wait" ([#462 comment 8274433895](https://github.com/jerrodtuck/vilya/issues/462#issuecomment-8274433895)). This entry has effect when the operator merges its PR.

**Replaces:** section 4 of the Architect ruling of 2026-12-28 ([comment 8175885926](https://github.com/jerrodtuck/vilya/issues/462#issuecomment-8175885926)) and, in the 2026-12-29 entry (#462), "A merge that deploys to production waits for the operator" and "The fourth value is set for no repository". In the 2027-01-01 entry (#475), a blank row is still read as `yes`, but it no longer stops a `tests-only` merge.

**Options considered:**
1. **Covered by default** ← chosen.
2. Keep the limit — cost: the merge part does nothing until the operator records an exception in each repository.
3. A `deploy` word in the command — cost: one more word to remember.

**Applied with #475:** the decision names `tests-only`, so a `local-smoke`, `live-only` or missing routing that deploys still waits. Where a merge does not deploy, each merge routing qualifies as #475 says.

**This repository:** the row stays `yes`.

**Accepted cost:** In each repository a production deploy can run with no person present. A code deploy can be reverted at the end of the grant; a data migration cannot.

## 2027-01-01 — The merge part of an operator grant covers each merge routing (#475)

**Decision:** A grant with the merge part covers a PR of each merge routing: `tests-only`, `local-smoke`, `live-only` and a missing routing. For `local-smoke`, the recorded smoke of the builder on its own stack is enough, and the operator looks after the merge. A `live-only` PR keeps `Refs` and its issue goes to Verifying. For a missing routing, the orchestrator records a routing first. Operator words: "change grant rules to cover all merges." (operator-direct in the Nenya orchestrator chat, 2027-01-01T05:51Z, relayed to this change; the same words are recorded on #475 from the iant orchestrator chat). This entry has effect when the operator merges its PR.

**Replaces in the 2026-12-20 entry (#422):** the class limit `tests-only`, for a grant of each kind. That entry rejected "any routing" as option C. The standing merge authorization (#379) keeps its class limit.

**Options considered:**
1. Keep `tests-only` — cost: in a repository where most PRs are `local-smoke` or `live-only`, a grant merges almost nothing.
2. `live-only` only after its live test passed before the merge, with a row that opts in for each repository (#475, options A and B) — cost: one more row for each repository, and narrower than the operator's words.
3. **Each merge routing, with every other gate** ← chosen.

**Unchanged:** the fixed gates, lab or host work, the row **Merge deploys to production** (blank is `yes`), and the operator turn for a PR that changes the merge rules, an authorization record or the grant rule.

**Accepted cost:** Under a grant, no person looks at a `local-smoke` change before it merges, and a `live-only` change is on the default branch before its live check. A wrong change needs a revert or a second PR.

## 2026-12-29 — `/vl-grant` is the command for the timed grant, and a merge that deploys waits (#462)

**Decision:** A new skill, `vl-grant`, gives, shows and revokes a timed operator grant. The typed line of the operator is the grant message. Only the operator starts the skill. `all` counts only as a word of the typed command. On a host where the typed command has no measured form, the skill gives no grant. During a grant with the decision part, the Architect rules after a check of the grant issue, and a ruling clears no fixed gate and no merge limit. A merge that deploys to production waits for the operator, unless the Repo config row **Merge deploys to production** says otherwise. Architect ruling on #462 (comment 8175885926), asked for by the operator on 2026-12-28. Plan: comment 8188897051.

**Options considered:**
1. A section and an example message in each orchestrator entry — cost: the operator still does not see the grant in the skill list.
2. A page on the site that builds the message — cost: no status and no revoke.
3. **A skill** ← chosen.
4. For a merge that deploys, no way to open it — cost: in a repository that deploys at each merge, the merge part does nothing.
5. For a merge that deploys, no rule — cost: a merge deploys with no person present.

**This repository:** the row is `yes`, because a merge to `master` deploys the site (measured, #462 comment 8175904770). The fourth value is set for no repository.

**Measured (#462, 2026-12-29):** Claude Code desktop 2.1.358 and terminal 2.1.349 record a typed command in a form that a message, a paste, a peer message, a tool result and a summary do not have. The host refused a start by the model. Codex and Cursor are not verified.

## 2026-12-28 — Night-shift is retired; the timed operator grant is the one way to do unattended work (#452, #451)

**Decision:** Remove the night-shift flow: the skill `vl-night-shift`, its workflow and two templates, the canon section, the two `night-shift:*` label rows and label-script entries, and the site page. Unattended work uses the timed operator grant of #451 (`skills/vl-orch-codex/references/operator-grant.md`). Operator-direct on 2026-12-28, recorded in the body of #452. Plan: #452 comment 8156827253.

**Options considered:**
1. Keep night-shift beside the timed grant — cost: two unattended flows to maintain, and one of them had no use since July 2026.
2. **Retire night-shift** ← chosen.

**Kept:** `needs:plan`, `plan:ready`, `needs:decision`, the Planner flow and native blocked-by links.

**History:** Closed issues, old changelog fragments, older entries of this file and the two retired specs keep their text. The evaluation scripts and their gate ids also stay, because they replay pinned old commits (#452 comment 8170437316 and the answer to it).

**Accepted cost:** No scheduled job starts work. The operator must give a grant in an orchestrator chat. A product repository that copied the two templates keeps its copies until its own board removes them.

**Ruled 2026-12-31:** `vl-update` removes the dead link of a retired skill after the pull (#452 comment 8274385987). Rejected: a manual step on each machine, and no change.

**Open:** The operator decides the labels, the runner and the secret.

## 2026-12-28 — A timed operator grant covers dispatch, PR acceptance, merge and decisions (#451)

**Decision:** The operator can give one grant for a stated time in the orchestrator chat. The message names each part: dispatch, PR acceptance, merge, decisions. It ends at the stated time or at a revocation. A normal operator message does not end it. During a grant with the decision part, no decision waits for the operator. The orchestrator decides what it needs to continue. The Architect rules on direction and architecture decisions. The operator corrects at the end. The grant rule is one file, `skills/vl-orch-codex/references/operator-grant.md`. The merge limits stay in `/vl-merge-pr`. Operator-direct on 2026-12-28, recorded on #451: the body, the amendment (comment 8156650154) and the confirmation (comment 8156709527).

**Replaces in the 2026-12-20 entry (#422), for a timed grant only:** the grant covered merge only; it ended at the next operator message; no record of it existed except the merge notes. A grant with no stated time keeps those three rules. The merge limits are unchanged, and a PR that changes the grant rule is now never covered.

**Options considered:**
1. Keep the #422 rule — cost: the operator's practice stays outside the written rule.
2. A grant with no written limits — cost: no boundary for an irreversible action with no person present.
3. An irreversible or direction fork waits for the operator as `needs:decision` — cost: work stops on that issue until the operator returns.
4. **A timed grant with written limits, and the Architect rules on direction forks** ← chosen.

**Additions of the Planner plan (comment 8156766282), not operator words:** the grant issue as the record and the report location; the session identity check; the 30 minutes for the Architect; the eligibility of an issue with no `plan:ready`. The Architect can change the first and third in review.

**Accepted cost:** No person reviews a PR before a merge under a grant. Work that follows a corrected decision is done again.

**Consequences:** On Claude Code a session reads its identity from `CLAUDE_CODE_SESSION_ID` and can read its own transcript file, so the rule requires both checks there. Codex and Cursor have no verified identity source; there the grant also ends when the session cannot quote it.

**Not verified:** No actual grant has run. The identity and transcript reads were measured in one Claude Code worker session, not after a summary. `vl-arch` step 5 still says that the operator decides real forks; this change does not edit it.

## 2026-12-27 — Go crucible: slice rules with a named source for each rule (#443)

**Note, 2027-01-01 (#481):** The exemptions for a small command and for a protocol or single-purpose library no longer apply. See the entry of 2027-01-01 (#481).

**Decision:** Add `vl-crucible-go` as the Go variant. Its slice rules are Vilya design intent. Each rule names its go.dev or golangci-lint source, or it is marked as a Vilya convention. The operator asked for the variant on 2026-12-27 (operator-direct, recorded in the body of #443). The Planner corrected the proposed rules in the plan on #443. The worker checked them against the sources on 2026-12-27.

**Options considered:**
1. Keep manual Go review with no variant — cost: no shared standard for a Go repo, and no review that names slice faults.
2. **Add a Go variant that marks each rule as a Go rule or as a Vilya convention** — cost: one more skill and its listing and delivery checks; each rule needs a source check. ← chosen
3. Give the seven proposed rules as Go rules — cost: lowest writing cost, but go.dev does not state five of them, so a finding would cite a Go rule that does not exist.
4. Demand slices from each Go repo — cost: a small command and a protocol library get packages and layers that they do not need.

**Why:** The source check changed these parts of the proposal and of the plan.
- **Layer package names.** go.dev calls `util`, `common`, `misc`, `api`, `types` and `interfaces` meaningless names ([CodeReviewComments](https://go.dev/wiki/CodeReviewComments#package-names)). It does not name `handlers`, `services` or `models`. The layer-package finding is a Vilya convention.
- **`internal/`.** The rule depends on the import path above the `internal` directory, not on the module ([internal packages](https://pkg.go.dev/cmd/go#hdr-Internal_packages)). So `internal/` at the module root does not separate slices, and `<feature>/internal/` does. The plan said "hides a package from other modules only"; the skill gives the path rule.
- **Import cycles.** The spec makes them illegal ([spec](https://go.dev/ref/spec#Import_declarations)). A cycle is never a finding. The workaround package or interface is.
- **Interfaces.** [CodeReviewComments](https://go.dev/wiki/CodeReviewComments#interfaces) puts an interface in the package that uses it. That page is a list of review comments, so the skill accepts a justified exception. An interface with one implementation is 🟠, not a blocker.
- **`main`.** go.dev does not say that `main` holds no logic. [Organizing Go code](https://go.dev/blog/organizing-go-code) says that `package main` is often larger than other packages. The rule is a Vilya convention for a program with more than one feature.
- **Package-level state.** go.dev does not prohibit globals. The guidance is a Vilya convention, and it is 🟡.
- **Windows code.** `//go:build windows` is not the only correct form. A file name with the suffix `_windows.go` is an implicit constraint ([build constraints](https://pkg.go.dev/cmd/go#hdr-Build_constraints)). The plan named only the first form.
- **Context.** The source says "most functions", and it documents two exceptions ([contexts](https://go.dev/wiki/CodeReviewComments#contexts), [Contexts and structs](https://go.dev/blog/context-and-structs)).
- **Errors.** `%w`, `errors.Is` and `errors.As` are confirmed. The source also says when not to wrap: a wrapped error becomes part of the API ([Go 1.13 errors](https://go.dev/blog/go1.13-errors#whether-to-wrap)).
- **Modules.** `./...` does not enter a directory with its own `go.mod` ([package patterns](https://pkg.go.dev/cmd/go#hdr-Package_lists_and_patterns)). Each module is reviewed and checked as its own unit.
- **Lint.** `depguard` checks imports against allow and deny lists for a file glob. It is not enabled by default, and with no rule it allows the standard library only ([golangci-lint](https://golangci-lint.run/docs/linters/configuration/)). The linter list names no linter for import cycles or layers. A missing lint rule alone is 🟠.
- **Exemptions.** [Organizing a Go module](https://go.dev/doc/modules/layout) recommends one package for a basic command or library. So a small command, a protocol library and a generated package are exempt from the slice rules.

Two more rules came from the trial review on real Go changes: a read of the files of another slice by path is a boundary fault, and a change to an existing legacy feature in a large `main` package is 🟡, not 🔴.

**Consequences:** The core prompt and the severity contract stay byte-equal to the other variants, as in the entry of 2026-07-18 for #175. The SOLID examples, the non-negotiable examples, one line of the output order and the bar speak Go. The skill installs no tool and adds no Setup preset. A Go repo sets its own `Crucible variant` row through its own process. The brownfield clause blocks new boundary faults and demands no full rewrite.

**Evidence:** [#443](https://github.com/jerrodtuck/vilya/issues/443) (body, plan comment 8123739819, trial summary); base `3bc8e8792692033c1e02797a59b4331528e7ccf8`; prior entries `2026-10-09 — General Python crucible with feature boundaries (#376)` and `2026-07-18 — Crucible variants: narrow the shared-core claim to core prompt + severity contract; stack-adapt the straggler examples (#175)`. The pages were read on 2026-12-27. Not verified: the `depguard` example was not run; the skill was not run on Codex or Cursor; no Go repo has adopted it.

## 2026-12-21 — One operator reset command returns a lab slot; a recovery record is optional on this host (#429)

**Decision:** The operator resets a lab slot on this host with one elevated command, `Reset-LabSlot.ps1 -Slot 01|02 [-Force]`. The command restores the recorded baseline, deletes only the checkpoints below it, starts the VM, runs the standard verifier and releases the lease `Available` (new generation, empty token) only when each step passes. Otherwise the lease stays `Blocked` with no grant, and the operator can run it again. For slots on this host, the operator's own elevated run is the recovery authority; a recovery record and a hash pin are not necessary. The architect accepted each Planner recommendation (Q1 A, Q2 C, Q3 A, Q4 B, Q5 A, Q6 B) with four conditions, and the operator ruled "all recommended" (operator-direct, relayed on #429).
- Q1 A: only the operator runs it. It refuses without elevation, in a non-interactive host and when a script calls it (condition 1).
- Q2 C: the five recovery modes and `Resume-TestVmReturn.ps1` stay unchanged. No new mode.
- Q3 A: a short local log in `%LOCALAPPDATA%\Vilya\Lab\resets\<slot>-<UTC>`. The command prints what it discards before the first change and asks no question. No token, password or credential data goes into the log or the output (condition 2).
- Q4 B: it refuses while a live process holds the VM lock. An unexpired `Reserved` lease needs `-Force`. The read-only status shows `last_operator_reset` (condition 3).
- Q5 A: no person or agent edits or releases a lease file by hand. This command is the one supported release outside the checked return.
- Q6 B: `Available` keeps one meaning: baseline restored, VM `Running`, verifier passed (condition 4).
- The delete rule deletes only checkpoints below the recorded baseline. `clean-windows`, the parent of the baseline, stays (Planner correction, accepted).

`skills/vl-lab/SKILL.md` changes three rules. "Recovery boundary": for a slot on this host, the operator's elevated run of the command is the recovery authority. The skill-level "no force recovery" rule names the operator reset as the one exception. "Return and release" keeps "no automatic force or retry": the engine never starts a reset.

Five parts are Planner consult-note defaults, not operator words. The operator or the architect can change each on #429:
1. The calling-script check refuses when a script frame other than the entry and its engine file is on the call stack.
2. A checkpoint that a removal check retains is printed with its reason, and the slot is released if the verifier passes.
3. An unreadable (with `-Force`) or absent lease starts at generation 1. The token check keeps an old grant invalid.
4. The log folder is `%LOCALAPPDATA%\Vilya\Lab\resets\`, with no `-LogRoot` parameter on the entry.
5. The order is restore, delete, start, verify, with one verifier run.

**Options considered:**
1. Q1, who runs it: **(A) the operator only** ← chosen; (B) also a worker script that the operator approved — cost: a reset inside a script that the operator did not read line by line.
2. Q2, what it replaces: (A) remove `Resume-TestVmReturn.ps1` and the five modes — cost: a large deletion in guarded code and no path that keeps the evidence of a blocked guest; (B) keep the modes — cost: their code and tests stay; **(C) as B, no new mode, decide the removal after real resets** ← chosen.
3. Q3, evidence: **(A) a short local log, print before the change** ← chosen — cost: guest results that no one exported are lost; (B) also refuse a `Dirty` journal without a switch — cost: one more switch.
4. Q4, an active lease: (A) refuse only for a live lock holder — cost: a reset can break an attended cycle with no warning; **(B) as A, and an unexpired `Reserved` lease needs `-Force`** ← chosen; (C) always continue — cost: two programs change the VM at the same time.
5. Q6, the end state: (A) stop after restore and release — cost: `Available` would not mean a verified baseline, and the next session needs one more elevated start; **(B) start, verify, release only on pass** ← chosen — cost: one boot and one verifier run per reset.

**Why:** The operator's direction is to stop making the lab more difficult than it needs to be. The lab is two slots on the operator's own machine, and the operator approves UAC for each elevated step. The recovery-record process cost four cycles on two slots on 2026-12-20/21, each with a worker session, a hash approval and an elevated command.

**Consequences:**
- New pinned file `TestVm.SlotReset.ps1`. The `SourcePins` hashes of `TestVm.Lease.ps1` (status field, Reserve copies `last_operator_reset`) and `TestVm.Transport.ps1` (one read-only action, `ListCheckpoints`) change. Every session plan and recovery record must be pinned and approved again. `Reset-LabSlot.ps1` is not a pinned name.
- `Assert-TestVmGrant`, `Enter-TestVmLock`, `Invoke-TestVmCheckedReturnLocked` and each recovery mode are unchanged. The reset takes the VM lock with its own code, because it must accept an abandoned lock.
- A forced reset ends the cycle that holds the lease; its next engine call fails at the grant check. A reset discards guest results that no one exported; when they matter, use a recovery mode first.
- A `Blocked` slot stops unattended cycles (#414) until the operator runs the reset. Recovery stays with the operator.
- The free-space gate does not stop a reset.
- Outcome checkpoint (architect): after the live run on each slot and the first real reset of a blocked slot, the architect compares the cost with the record cycles of 2026-12-20/21 and then puts the removal of the recovery modes (Q2 A) to the operator.

**Evidence:** #429 issue body; Planner options comment 7921800340; architect rulings and conditions comment 7922047768; Planner kickoff and verify plan comment 7922251117; operator ruling comment 7922425047; `Test-TestVmSlotReset.ps1` (S1–S15). Earlier entries: 2026-12-19 and 2026-12-20 (#402) and 2026-12-21 (#424).

## 2026-12-21 — Remove each run's own checkpoint at the checked return, and gate cycles on free space (#424)

**Decision:** The checked return removes the run checkpoints that its own run recorded, after the first baseline verification passes, and verifies again before it releases the slot. Reserve and each return refuse below a configured free-space minimum. This delivers #424 items 1–3 and the deferred #410 item 4.
- `Checkpoint-TestVm.ps1` records each run checkpoint ID, name and disk paths in the lease (`run_checkpoints`). A lease with no record has no removal.
- New return order: Export, Restore, Ready, Verify, remove (newest first), Verify, Clean journal, Available.
- A recorded checkpoint is removed only when its ID and name match one checkpoint, it is not the baseline, not the current parent and has no child. Any other is retained and recorded with its reason, and the return continues.
- A removal error, a wait timeout or a failed second verification leaves the lease `Blocked`. An absent recorded checkpoint counts as removed in a later recovery return, after the same wait for its disk files and any merge.
- Free-space minimums: 40 GB for Reserve and 10 GB for a return, host values in `lab-slots.json`. The gate covers Complete, every Resume mode and both session returns, and refuses before any lease write.

Four parts are consult-note defaults from the Planner, not operator words. The operator can change each on #424:
1. A checkpoint that fails a removal check is retained, recorded and the slot is released (not left `Blocked`).
2. The minimums are 40 GB and 10 GB. The 10 GB value has no measurement yet.
3. The return verifies before and after the removal.
4. No option keeps a run checkpoint; no guarded entry removes a retained checkpoint (amendment 1).

**Options considered:**
1. (A) Keep every run checkpoint (the earlier behavior) — cost: about 17–22 GB per run, and a full drive paused slot 02 on 2026-12-21.
2. **(B) Remove only this run's recorded leaf checkpoints inside the checked return, between two verifications, with a free-space gate** — cost: a destructive Hyper-V write in the return path, a lease format addition and new `SourcePins`. ← chosen
3. (C) A separate cleanup entry for named checkpoints — cost: more code in a destructive path. Amendment 1 removed it, because a one-time reset run did that cleanup.

**Why:** The issue measured 79–85 GB of run checkpoints per slot. The one-time reset (#424 comment 7899837279) freed 79.24 GB on slot 01 and measured that Hyper-V deletes a leaf checkpoint in at most 0.2 s with no merge.

**Consequences:**
- The `SourcePins` hashes of `Checkpoint-TestVm.ps1`, `TestVm.Lease.ps1`, `TestVm.Recovery.ps1`, `TestVm.Runner.ps1`, `TestVm.SessionEngine.ps1` and `TestVm.Transport.ps1` change, and `TestVm.FreeSpace.ps1` and `TestVm.RunCheckpoint.ps1` are new pinned files. Every session plan and recovery record must be pinned and approved again.
- The #414 plan's checkpoint M1, made by a direct call, has no record and stays. Its run checkpoint then has a child and is retained.
- Session admission still checks four operation ceilings for the return. A return with a recorded checkpoint can use six.
- Four existing suites got one line each that replaces the measurement with an ample value (orchestrator ruling, #424 comment 7901215250). No assertion changed.

**Evidence:** #424 issue body; Planner plan comment 7899546855 and amendment 1 comment 7899627660; reset report comment 7899837279; orchestrator ruling comment 7901215250; `Test-TestVmRunCheckpoint.ps1`.

## 2026-12-20 — Temporary operator merge grant for tests-only PRs, given in the orch's own chat (#422)

**Decision:** The Vilya skills honor a temporary merge grant that the operator gives in the chat of the orch that merges. The rule is its own section in `skills/vl-merge-pr/SKILL.md` ("Temporary operator grant"), next to "Standing merge authorization". It covers only `tests-only` PRs that pass every minimum gate of the standing rule. It never covers `local-smoke`, `live-only`, lab or host work, or a PR that changes the merge rules or an authorization record. The grant ends at the operator's next message in that chat, at an end that the operator stated, or when the orch cannot quote the grant. Each merge leaves a note on the owning issue that quotes the grant. Night-shift never merges. The operator confirmed the scope on 2026-12-20 ("Scope is right", operator-direct in the `vilya-orch` chat, relayed via the #422 issue body and found by the Planner's transcript search).

Four parts are defaults from the Planner's consult notes, not operator words. The operator can change each before the implementation merges:
1. **No separate grant record.** Each merge note quotes the grant. After a crash or a new session, the grant is gone.
2. **Time limit.** An end that the operator states ends the grant. No limit is added when the operator states none.
3. **Lab or host work.** Work that runs on or changes a lab VM or the host computer, and code or instructions that control them, for example a file under `skills/vl-lab/`.
4. **Unclear words.** They give no grant. The orch asks one question, and no answer means no grant.

**Options considered:**
1. (A) No temporary grant. Only a standing record or a per-PR operator turn merges — cost: the orch refuses or ignores the operator's chat permission, and tests-only PRs wait while the operator is away.
2. **(B) A narrow temporary grant: `tests-only`, every standing gate, its own source, end and fail-closed rules** — cost: no human reads the diff of a covered PR before it merges. One more rule to keep correct on three hosts. ← chosen
3. (C) A broad grant: any routing, or any words such as "whatever you need" — cost: `local-smoke` needs a human at the screen, `live-only` needs the live environment, and the orch decides merge rights from words that do not name a merge. Outside the scope that the operator confirmed.

**Why:** The operator said on 2026-12-20 (operator-direct, `vilya-orch` chat): "sometimes i do give permission to orch to merge without my perm because i am going to be [away] but don't want to be a blocker." The skill named only the standing record, so an orch that followed the text could refuse that permission. Option B reuses the standing rule's class and gates by link, so the two exceptions cannot drift apart.

**Consequences:**
- No merge right exists until the operator writes a grant in an orch's own chat. This entry, the issue and the PR are not grants.
- A grant does not survive a new session, a crash or lost context. The operator gives a new one.
- Merge notes quote operator chat text on the owning issue. In a public repo that quote is public.
- The early check against 2026-12-20 shows that this rule would not have merged PRs #416–#419. #416 is `live-only`, #417 is `local-smoke`, and #418 and #419 change files under `skills/vl-lab/`. #419 also carried `Refs #413`, not `Closes`.
- No merge ran under a grant in #422. The first real use is the proof.

**Evidence:** #422 issue body (scope and operator quotes) and comment 7895635311 (Planner kickoff, verification plan and consult notes 1 to 4); prior entry `2026-12-20 — Standing merge authorization for tests-only PRs, narrow and opt-in (#379)`; PR #421 (`fb080e2`).

## 2026-12-20 — Standing merge authorization for tests-only PRs, narrow and opt-in (#379)

**Decision:** Option B. The Vilya skills honor a standing merge authorization that a repo records, narrowly. The rule is one shared section in `skills/vl-merge-pr/SKILL.md` ("Standing merge authorization"). Only `tests-only` PRs qualify, only on the orch seat, only with a `Merge authorization` row and an operator-decided dated `docs/DECISIONS.md` entry in the same repo, and only when every minimum gate holds. If one item fails or cannot be checked, the orch does not merge and the operator turn applies. Night-shift never merges. Vilya's own row is `none` (decided by the operator, 2026-12-20, operator-direct relayed via `vilya-orch`: "Go with option B for #379.").

Two parts are defaults, not operator words. The operator can change either before the implementation merges:
1. **Hosts:** one rule for all three orch hosts (Claude Code, Codex, Cursor), not Cursor only.
2. **Rules:** rules 1 to 8 of the Planner's decision request apply as written.

**Options considered:**
1. (A) No. Each merge keeps its operator turn — cost: each PR waits for an operator turn. Tirith PRs #28, #29 and #30 each waited. The Tirith record keeps no effect.
2. **(B) Yes, narrow** — cost: no human reads the diff before a `tests-only` merge. The tests, the crucible and the gates are the only review. New rules to keep correct on three hosts. ← chosen
3. (C) Yes, broad: any merge routing — cost: `local-smoke` needs a human at the screen, and `live-only` needs the live environment. A wrong merge has no human check at all. Not planned.

**Why:** The operator asked to stop the babysitting of tests-only merges (#379 request 3). Option B reuses the gates that the operator decided in the Tirith record as the fixed minimum and keeps every other routing with the operator. One shared rule cannot drift between hosts.

**Consequences:**
- No repo gains a merge right from this entry. A repo opts in only with its own row and its own operator-decided record. Vilya has no row value other than `none`.
- The Planner's merge routing becomes load-bearing. A wrong `tests-only` routing in a kickoff removes the human check for that PR.
- The shared minimum protects only `docs/DECISIONS.md`. A repo record adds its own protected paths (Planner consult note 2).
- The record must be in the same repo as the row. The `jerrodtuck/tirith-frontend` row links the `tirith-engine` entry, so it has no effect until that repo has its own entry (consult note 3).
- The `jerrodtuck/tirith-engine` record of 2026-10-17 can take effect when the Tirith seats load the new skill text. A Tirith entry quotes the operator on 2026-11-03: "Approving PRs is my decision with /vl-merge-pr". The operator confirms or revokes that record in `tirith-engine`; this entry does neither.
- Setup → Regenerate keeps a recorded `Merge authorization` value exactly and never writes one.
- No merge ran under the rule in #379. The first real use is in a repo that records a row.

**Evidence:** #379 comments 7892559059 (Planner decision request, options, rules 1 to 8), 7892696712 (operator ruling, option B), 7892836574 (kickoff, verification plan and consult notes).

## 2026-12-20 — One elevated session per lab cycle; admin runner retired (#402)

**Decision:** Keep the design on master: one elevated Windows PowerShell 5.1 session for each lab cycle, thus one UAC prompt for each session. Retire the `NaryaLabRunner` account, scheduled task, profile and `C:\ProgramData\NaryaLabRunner`. Branch `codex/402-runner-setup` (`57ea47b`) is superseded and will not be merged (decided by the operator, 2026-12-20).

**Options considered:**
1. (a) Accept Hyper-V Administrators and run non-elevated — cost: one small PR to three elevation gates and the docs. No UAC prompt. It depended on a PowerShell Direct probe that had not run.
2. (b) Keep the admin runner — cost: a package, a local Administrator account with a password stored by Task Scheduler, a highest-privilege task and pinned jobs. The install was not yet verified. Each new product job needs a package rebuild and a new hash approval.
3. **(c) One elevated session per cycle, runner retired** — cost: one UAC click for each cycle. An unattended run is not possible. ← chosen

**Why:** The reason on record from the operator is that (c) agrees with the vl-lab rule "Do not add a privileged service." The elevation check adds two measured facts. A normal operator token already carries Hyper-V Administrators, thus the runner added a privileged account and did not protect the VMs. Option (a) depended on a step that was not measured when the operator decided, because the slot 02 probe stopped before it reserved.

**Consequences:**
- The runner is removed from the host (orchestrator readback).
- Guest credential enrollment stays under the operator account.
- A seat that runs unattended cannot run a lab cycle.
- #410 and #412 carry "Option (c) stays" as a constraint.
- The review of the last UAC prompt is deferred. PowerShell Direct has since passed from a non-elevated token; two steps are not measured. #414 owns that review.

**Evidence:** #402 comments 7880093145 (elevation check, options and costs), 7880165001 (probe stopped), 7880195592 (decision), 7880230318 (runner removal readback), 7880632020 (first slot 02 cycle and the non-elevated PowerShell Direct result).

## 2026-12-19 — Vilya owns the shared lab engine, with one guest account and one host session per reservation (#402)

**Decision:** Three forks were settled on 2026-12-19.
1. **Home of the engine.** Vilya owns the lab skill and the executable reservation, snapshot, status, reset and release engine. Product repos keep only product scenarios, configuration and a pointer or a thin forwarding entry (decided by the operator, operator-direct).
2. **Guest account.** Both slots use the guest-local administrator `lab-admin` with one password unique to the pair. The runner identity reads it through CurrentUser DPAPI with a binding for each VM. A recovery login is in 1Password, off the normal run path (approved direction on this issue).
3. **Host approvals.** One supervised finite host session covers one reservation: checkpoint, preflight, scenario, export, checked rollback and allowed recovery (operator feedback, relayed by the CygNetMCP architect; attributed, not operator-direct on this issue).

**Options considered:**
1. Home of the engine:
   - Keep the split: the reusable runner, transport and lease engine stay in Anor (#825, draft PR #838) and Vilya holds the skill only — cost: two repos to keep in step, and each consumer depends on Anor.
   - Copy the engine into each product repo — cost: more than one maintained variant. The decision text rules this out.
   - **Vilya holds the skill and the engine** — cost: one migration with recorded provenance of the Anor changes, and a consumer adoption check. ← chosen
2. Guest account:
   - An account selected for each slot, with a password prompt in routine runs — cost: a prompt in each run.
   - **One `lab-admin` account for the pair, read through CurrentUser DPAPI** — cost: one enrollment for each VM ID, bound to one Windows identity. ← chosen
3. Host approvals:
   - One host approval for each command — cost: the operator reported that repeated host approvals are unsustainable.
   - A persistent privileged service or task, cached elevation or a UAC policy change — cost: new standing privilege. The direction rules these out.
   - **One supervised finite session per reservation** — cost: one approval for each session, and a person must attend. ← chosen

**Why:** The operator's words for fork 1 were: "Let's make Vilya the canonical home so every project uses the same workflow." Fork 2 removes routine prompts and keeps host and production credentials out of the lab. Fork 3 decreases host prompts and keeps UAC, real installer consent and exact authority scope.

**Consequences:**
- PR #403 moved the engine to `skills/vl-lab/resources/test-vm/`. PR #404 added the one-session path.
- Anor draft PR #838 is a migration input. It is not merged to get its code.
- Passwords, credential blobs and lease tokens stay out of chat, issues, logs and Git.
- The consumer adoption check is not done. Anor's `scripts/test-vm/` still changes VMs with no reservation check, and `vl-lab` is not installed on the host skill folders. #413 owns both.
- The 2026-12-20 entry settles how the session is elevated.

**Evidence:** #402 comments 7870010986 (home of the engine), 7872549450 (guest account), 7875199459 (host session), 7874155563 and 7874182342 (live acceptance on both slots, reported by the owning seats); PR #403 (merged 2026-12-19), PR #404 (merged 2026-12-19); Anor #825.

## 2026-10-09 — General Python crucible with feature boundaries (#376)

**Decision:** Add `vl-crucible-python` as the general Python variant. Retain ML, FastAPI and Django variants for their specialized concerns. The operator approved this choice on 2026-10-09 in the Vilya architect chat.

**Options considered:**
1. Reuse the ML variant everywhere — lowest delivery cost, but imports notebook, training and data-science assumptions into unrelated Python projects.
2. **Add a general Python variant** — one additional skill and its delivery/routing checks; reuses the established review method. Chosen.
3. Extract a generic inheritance/composition system across all variants — larger migration and loading complexity without evidence that this gap requires it.

**Why:** The inspected master has three specialized Python variants and no generic one. Existing open/closed issue searches found their original #160 family and #175, not a general variant. Feature ownership and explicit import boundaries address this gap without introducing framework conventions.

**Consequences:** #376 defines the architecture and delivery scope. The new variant preserves the byte-identical core prompt and severity/reporting contract from [#175](https://github.com/jerrodtuck/vilya/issues/175), with general Python examples elsewhere. Entrypoints import slices; slices import shared primitives. Cross-slice internal imports and cycles are prohibited. Necessary public-contract collaboration requires justification. Packaging, validation and enforcement choices remain proportional to the project; specialized reviews remain selectable, one variant per repo. Existing brownfield rules apply.

Vilya orch owns planning, implementation and normal independent review. One bounded unit covers the skill and affected delivery/documentation. No new inheritance system, extra writing-audit agent, paid call or merge authorization.

**Evidence:** [#376](https://github.com/jerrodtuck/vilya/issues/376); inspected master `1b8e15f1b58fd2b419656c1f3dc79fc3c7454fce`; prior entry `2026-07-18 — Crucible variants: narrow the shared-core claim to core prompt + severity contract; stack-adapt the straggler examples (#175)`. [PyPA](https://packaging.python.org/en/latest/discussions/src-layout-vs-flat-layout/) supports packaging distinctions; [import-linter](https://import-linter.readthedocs.io/en/stable/contract_types/) documents boundary enforcement. The VSA policy is Vilya design intent; implementation and live adoption are unverified.

## 2026-10-09 — Interpret ASD-STE100 Issue 9 for Vilya planning (#373)

**Decision:** Apply the complete Issue 9 rules and dictionary to the planning prose already approved under #341. Use one short Vilya interpretation and consult the source where needed. The operator requested this architect interpretation on 2026-10-09. It clarifies [the full-STE decision](https://github.com/jerrodtuck/vilya/issues/341#issuecomment-6092397095) and [implementation authority](https://github.com/jerrodtuck/vilya/issues/341#issuecomment-6092446002).

**Options considered:**
1. Load all 434 pages into every planning session — cost: repeated context and irrelevant dictionary material, without proving correct use. Rejected.
2. Return to a small clarity subset — cost: fewer lookups, but discards the approved full-standard requirement. Rejected.
3. **One compact interpretation, complete rule coverage, dictionary lookup as needed** — cost: initial mapping and careful plan review. Chosen.

**Why:** The standard separates 53 rules from its reference dictionary. It permits software vocabulary under specified technical-term categories. It does not prescribe Markdown layout or Vilya authority. Sentence limits alone cannot establish correct meaning. Sources: general introduction ii/vii, rules 1.1–1.14 and 9.1–9.4, dictionary introduction 2-0-3–2-0-20.

**Interpretation:**
- **Scope and coverage:** Apply to planning notes, kickoffs, verification plans and worker instructions across Codex, Cursor and Claude. Classify passages by function: instructions are procedural; explanations are descriptive. Keep these in separate lists. Account for all 53 rules across sections 1–9 with source numbers and justified applicability. Identify the eight general recommendations separately. The compact reference supplements the source; it is not another subset. Other chat prose retains current clarity defaults.
- **Structure:** Instructions have at most 20 words per sentence and normally one action. Preserve the simultaneous-action exception. Put a necessary condition before the command. Descriptive sentences have at most 25 words. Paragraphs cover one topic and have at most six sentences. Notes give optional information. Required actions, limits and stops belong beside the action. Sources: sections 4–6.
- **Vocabulary:** Check meaning, part of speech, forms and dictionary help. Prefer approved vocabulary. Keep a small glossary in the shared reference for necessary project terms, with meaning, noun/verb function and source category. Software nouns can qualify under 1.5 category 19; computer-process verbs under 1.12 category 2. These lists give examples, not exhaustive vocabularies. Technical verbs still require context and cannot replace accurate approved wording merely for convenience. No blanket jargon exemption.
- **Meaning and authority:** Preserve actor, action, condition, sequence, quantity, obligation, permission and uncertainty. Do not blindly replace “should” with “must,” or “may” with “can.” Change sentence construction when necessary. Descriptive passive voice is permitted when the actor is unknown; do not invent one. A software agent needs a technical-noun meaning; the dictionary's AGENT entry describes a material. Sources: rules 1.2–1.3, 3.6, 9.1–9.2 and the AGENT/may/MUST/should entries.
- **Literals and counting:** Preserve identified code, commands, paths, IDs, UI labels, quotations and evidence exactly. Apply section 8 counts to surrounding prose. Parenthetical prose needs its own count. Do not hide new prose in code, quotation marks or long hyphenated groups. Sources: rules 1.5 category 10, 1.14, 2.2 and 8.1–8.7; broader nonprose protection comes from the prior Vilya ADR.
- **Risk:** Apply section 7 to actual dangerous or damaging operations. Preserve the condition, prevention action and consequence, using an accurate domain risk category. An ordinary approval or ownership gate is not automatically a safety warning. Style creates no new risk, approval or workflow stage.
- **Brevity:** State each requirement once where needed. Repeat terms or conditions when clarity or correct execution requires it. Retain connecting words, articles and complete sentences. Link unchanged contracts and require access; keep task-specific authority, stops and acceptance self-contained. No arbitrary document-length or bullet-count cap. Sources: rules 4.2–4.5, 6.2, 9.4 and the prior brevity decision.

**Consequences:** Orch implements one authoritative policy in `vl-adhd` and short references in applicable host planning instructions. Existing plan review checks applicable rules, vocabulary against consulted entries, technical-term meanings and semantic preservation. Record the edition and actual checks in existing evidence. Mechanical counts or model assertions do not prove conformance. Incomplete required checks leave conformance unverified and the plan not ready. Use the already-scoped bounded examples; add no writing agent, review stage, certification system or measurement service.

**Source and evidence:** Operator-supplied local `docs/specs/ASD-STE100_ISSUE9.pdf`: Issue 9, 2025-01-15, 434 pages, 3,316,157 bytes, SHA256 `d1f4ea9e7cd6e46b47aa9057209f99e78c0e9cfc4e27a5b07895b05c1a166431`. Reviewed the general introduction, complete Part 1 explanations/examples (physical PDF pages 45–128), complete dictionary introduction (131–148), and selected entries. Visually checked the title, word-selection flowchart and modal entries. The word list (149–434) remains a lookup reference, not an exhaustively reviewed corpus. Internal edition/publisher identification is verified; independent publisher-file hash equivalence and Vilya prose conformance are unverified. Rule/page labels above are the standard's own labels.

The copyright notice (physical page 2) and distribution statement (38) restrict reproduction/public distribution. Preserve the supplied untracked local file. Do not put the PDF, dictionary or extracted standard text in a public commit/site/export. Publish Vilya's own interpretation and rule references with [the publisher source](https://www.asd-ste100.org/assets/files/ASD-STE100_ISSUE9.pdf). Local reading resolves the source-access blocker; it does not complete implementation or compliance checks.

**Ownership/stops:** #373 remains orch-owned, jerrodtuck/vilya board 8. Mirror this exact entry and the prior ADR once on the owning implementation branch in `docs/DECISIONS.md`; preserve history. Orch settles the plan and coordinates the bounded Sol/medium implementation with separate Sol/high code review. No added agents, merge, paid test/purchase, deployment, cleanup or archive authority. Preserve routing, pins, repair counts, locks and spending holds. #356 stays completed; #35/#37 stay Blocked. Checkpoint: continue. Architecture direction, not architect worker dispatch.

## 2026-10-09 — Full ASD-STE100 for planning prose, with explicit brevity (#341)

**Decision:** Adopt full ASD-STE100 for natural-language planning prose across Codex, Cursor and Claude Code. Add explicit brevity requirements: include only the next work unit's needs, state each fact/requirement once, link unchanged contracts, and remove introductions/recaps/commentary that add no decision or instruction. The operator selected this stronger policy in architect chat 01a12350-9b44-70e1-9383-e1d5304cef83 on 2026-10-09 after rejecting reliance on repeated general requests for concise model output and asking to make the call an ADR.

This supersedes the STE-inspired-only choice in `2026-10-03 — Shared clear writing and automatic presentation (#341)` for planning prose. The shared presentation policy and other prose defaults remain intact. Do not reopen completed #342/#344 or rewrite historical decisions.

**Options considered:**
1. Keep the existing five-rule STE-inspired subset — cost: least checking overhead, but broad clarity guidance has not satisfied the operator's reading needs. Rejected for planning prose.
2. Tighten a short plan template without full STE — cost: smaller implementation and review burden; still leaves sentence/word choices to general model judgment. Rejected as the sole control.
3. **Full ASD-STE100 plus explicit brevity requirements** — cost: obtain/pin the official rules and dictionary, account for permitted technical terms, revise prose and check conformance/completeness. This can add authoring/review effort and does not establish token or subscription savings. Chosen.

**Why:** The current `vl-adhd` already covers kickoffs, briefs and verification records, and `vl-plan` already loads it. The gap is not another skill invocation; the operator wants stronger authoring constraints for verbose planning notes. Full STE combines writing rules with a controlled dictionary, while document scope/repetition need explicit additional constraints. These are policy choices, not demonstrated efficacy or savings. Precedent: https://github.com/jerrodtuck/vilya/issues/341#issuecomment-5974655990 ; current scope: `skills/vl-adhd/SKILL.md` and applicable seat planning contracts.

**Consequences and acceptance:**
- Apply to procedural/descriptive prose in planning notes, kickoffs, verification plans and worker task instructions. Reuse `vl-adhd` as the single authoritative policy; reference it from seat/worker/copied teaching instead of pasting the full standard into every brief. Keep each plan self-contained for its bounded unit and require reading necessary exact source contracts.
- Full compliance means checked against a pinned official edition's applicable rules and dictionary, including permitted technical nouns/verbs; model self-report or plausible prose is insufficient. Resolve and record the official edition/source before implementation relies on detailed normative rules. Do not invent a partial ruleset and label it full compliance.
- Retain exact code, commands, identifiers, paths, quotations and evidence literals as clearly identified nonprose artifacts. Preserve goal/acceptance, scope/ownership, dependencies, alternatives/costs when needed, uncertainty, authorization, verification, repair history and stop conditions. If a rewrite changes these facts or gates, it fails acceptance. Do not replace a complete plan with a summary or hide unresolved requirements behind links.
- Conformance and semantic completeness are part of the existing orch plan review before publishing a plan as ready; do not automatically create another review agent/stage. Record the edition and actual checks, and leave conformance unverified when checks are incomplete. A plan that requires this policy is not ready until the missing validation/source is resolved. Reuse existing sufficient checks and independent review; a checker alone cannot prove semantic preservation.
- Verify bounded real before/after planning examples for all three hosts, necessary technical vocabulary/literals, a condition/stop gate, an uncertain dependency and a self-contained worker brief. Source/generated/copied teaching parity remains required where affected. These are instruction/prose checks, not new model benchmarks or claims of live host adoption.

**Ownership and follow-on:** Vilya orch is the sole follow-up filer/planner/implementation coordinator for jerrodtuck/vilya board 8, verified chat 01a1234f-68d0-76a3-8c9f-043f089749db (`vilya-orch`). Search current #341 children and open/closed prior work before filing only the missing bounded follow-up. The present check found #342/#343/#344 completed, and no matching full-STE child; orch must reconcile any later amendments. Keep this work separate from the reviewed reminder/handoff/naming units. Mirror this exact dated ADR once into `docs/DECISIONS.md` on the owning implementation branch, newest at top; arch is on master and does not edit shared history there. Update a dated design-intent spec if needed and affected canonical/generated teaching through that branch.

**Evidence and limits:** Current canonical skill sources and prior ADR excerpts were read. Official indexed sources describe rules plus a controlled dictionary: https://www.asd-ste100.org/STE_faq.html and https://www.asd-ste100.org/assets/files/ASD-STE100_ISSUE9.pdf . Direct fetches returned HTTP 403 in this architect session; the full official text/edition has not been inspected here, and no full-conformance audit was performed. Accessible complete authoritative text and a defensible check method are implementation dependencies, not an invitation to claim compliance from indexed excerpts. Effect on readability, accepted-work cost and subscription usage is untested.

**Authority/stops:** The operator authorized this ADR and prospective policy change, not default-branch implementation, a purchase/licence negotiation, model test, paid API call, model-policy change, merge, deployment, chat creation, cleanup or archival. Implementation remains Sol/medium with separate Sol/high actual-head review under current routing. Preserve active pins, repair counts, locks, financial holds/caps and the one continue/Compact/fresh-chat checkpoint. #356 stays completed; #35/#37 stay Blocked. dispatch: orch owns deduplicated implementation planning; this ADR is not an architect worker dispatch.

## 2026-10-08 — Standing Codex seats use explicit Sol models (#363)

**Decision:** The operator approved GPT-6.1 Sol/high for the standing Product Architect and GPT-6.1 Sol/medium for the standing Codex orchestrator. Operators select these settings in the Codex UI before invoking each skill because skill invocation cannot change the active chat model or reasoning effort. Bounded children may use other recorded phase settings; Astra remains an escalation after a recorded Sol impasse or capability failure. (decided by the operator, 2026-10-08).

**Options considered:**
1. Let each invoked skill switch its active chat automatically — cost: the current Codex desktop tool contract exposes no self-model mutation, so the instruction would promise unavailable behavior.
2. Keep the seat model implicit in the evaluation policy — cost: operators must infer setup and stale copied prompts can silently preserve superseded routing.
3. **Publish explicit standing-seat settings and dispatch correctly pinned children for other phases** — cost: one UI selection when seating or reseating each standing chat and explicit child pins. Chosen.

**Why:** The live operator check showed that invoking `$vl-orch-codex` did not change the active model. Official OpenAI Agents API documentation supports session updates for subsequent turns, but this desktop chat exposes no equivalent self-update tool. Issue #357 and merged PR #359 established Sol-first routing; #363 makes the desktop boundary and standing-seat choices explicit.

**Consequences:** The Architect page and `vl-arch` name Sol/high. The Codex Orch page, Setup, Planner, copied prompts and `vl-orch-codex` name Sol/medium. The canonical project template references the same #357 route. Historical Astra-first ADRs remain intact and are superseded by this entry for this operator. Existing project templates that copied the old policy require reconciliation; linked skills update from Vilya after pull and session refresh.

**Evidence:** Operator approval in this chat on 2026-10-08; issue #357 and PR #359; issue #363 and its [issue-first decision record](https://github.com/jerrodtuck/vilya/issues/363#issuecomment-6068335492); prior entry `2026-10-03 — Codex routing by phase, uncertainty and consequence (#347)`; [official session update boundary](https://developers.openai.com/api/docs/guides/agents-api/configuration).

## 2026-10-03 — Shared clear writing and automatic presentation (#341)

**Decision:** The operator approved evolving vl-adhd into a shared STE-inspired communication policy, with a companion visual capability. Seats select prose, tables, editable diagrams or interactive output according to the task; explicit operator direction overrides defaults. Ask only when a material usability/delivery choice cannot be inferred.

**Options considered:** Strict ASD-STE100 everywhere (cost: restrictive vocabulary and compliance verification); **STE-inspired clarity plus adaptive formats, chosen** (cost: explicit selection guidance and capability-aware examples); HTML for all substantial explanations (cost: generation/review/maintenance even when text suffices).

**Why:** Operator prefers the clarity subset and automatic task-guided visuals. STE includes rules and a controlled dictionary; appearance does not prove conformance. Keep full evidence and constraints in worker briefs, ADRs and verification records. This was cross-host design intent, not a tested recipe or a new Codex feature requirement.

**Consequences:** #342 owns writing policy, #343 owns companion visual procedures, #344 owns seat/site adoption. One authoritative policy, readable host fallbacks and no parallel tracker. Architect filed these once; orch alone owns later decomposition and implementation. No files were edited or implementation dispatched in the original decision.

**Original evidence:** Explicit operator approvals in the architect chat, 2026-10-03; [owning ADR](https://github.com/jerrodtuck/vilya/issues/341#issuecomment-5974655990); [official STE description](https://www.asd-ste100.org/faq.html); vl-adhd scope read in that planning session. Before/after acceptance examples were untested at decision time. Preserve that evidence limit.

**Implementation evidence, separate from design intent:** Merged #342/#343 contracts are adopted under [#344 settled plan](https://github.com/jerrodtuck/vilya/issues/344#issuecomment-5974738218) and [operator dispatch](https://github.com/jerrodtuck/vilya/issues/344#issuecomment-5975441367). Source, exported prompt, render, bundle and disposable-home installer checks validate delivery; they do not prove live session/model adoption, host-wide rendering or savings. Runtime results and precise limits are recorded on #344 and its PR.

## 2026-10-03 — Codex routing by phase, uncertainty and consequence (#347)

**Decision:** Operator approved latest supported Astra/high normal planning, Astra/xhigh justified hard planning, Sol/medium settled implementation, Luna/low ONLY bounded enumerated mechanical operations with objective verification, separate Sol/high independent review, and Astra/high or justified xhigh consequential design/security review. Preserve configurable capability-validated exact choices, scoped explicit overrides and active/resumed pins. This explicitly supersedes the earlier two-tier #329/#345 policy as the complete routing table and the historical high/high initial recommendation; historical records below remain intact. Other operators retain configured defaults without their own authorization.

**Options:** (1) Prior two-tier Astra/high → Sol/medium — cost: no mechanical eligibility or explicit review allocation; (2) **phase-aware tiers and bounded repairs, chosen** — cost: eligibility rules and durable exact-setting/repair bookkeeping; (3) automatic cheapest-first — cost: uncertainty and consequence shifted into rework.

**Why:** Operator wants reasoning budget invested in plans and lighter implementation. Complete plans, objective verification and independent review are the mechanism; model labels do not guarantee savings. Official model-selection guidance supports role allocation, not observed Vilya outcomes. No Vilya savings measurements are claimed.

**Consequences:** #347 owns Codex skill/entry/site teaching and bundled contract. Initial failure is detection, not repair. A repair is a corrective change plus targeted verification; failed/inconclusive checks are unsuccessful. At the second consecutive unsuccessful repair of the same unresolved defect/gate, stop before a third and return stable ledger, exact gate, changes, HEAD/diff, ownership and hypothesis to orch planning. Reruns, renames, unrelated passes, workers/resumes/branches do not reset counts. Meaningful targeted resolution closes an entry; regressions retain linked history. Revised allowances require explicit recorded authorized planning decisions. Earlier hard stops apply immediately. Keep full quality gates, independent review and operator merge authority. Capture lightweight actual phase/attempt/review/elapsed/usage evidence where available; missing usage is unavailable, not zero.

**Evidence:** [Operator-approved direction and ADR](https://github.com/jerrodtuck/vilya/issues/347#issuecomment-5975011992), [settled implementation plan](https://github.com/jerrodtuck/vilya/issues/347#issuecomment-5975070688), [#329 budget clarification](https://github.com/jerrodtuck/vilya/issues/329#issuecomment-5974775376), [official model-selection guidance](https://developers.openai.com/api/docs/guides/model-selection). Approved 2026-10-03; mirror on the owning feature branch. Source/packaging and teaching tests do not prove runtime routing, subscription savings or full #329 acceptance. Orch owns subsequent filing and dispatch; no new runtime router, telemetry or product-config model catalog.

## 2026-10-03 — Repo-owned component baselines and approval evidence (#328)

**Decision:** Add a cross-stack check of the repo's configured component baseline and custom-component policy at crucible review, per the architect's [full 2026-10-03 ruling](https://github.com/jerrodtuck/vilya/issues/328#issuecomment-5973370249). The product owns its library, constraints and approval policy; Vilya does not impose anduin-admin's approval-required rule on every repo.

**Options considered:**
1. Rely only on a chip-brief reminder — low teaching cost, but it does not enforce the check during review, which #328 identifies as the load-bearing point. Not sufficient.
2. Apply a universal library or custom-component ban — simple global wording, but it imports one product's policy into unrelated stacks, backend-only work and ordinary feature composition. Rejected by the architect ruling.
3. **Repo config plus actual-UI crucible checks** — costs two preserved config fields, inspection of the applicable catalog/version and traceable approval evidence where the repo requires it. Chosen; product-specific component lists remain in product records.

**Why:** #328 reports hand-rolled breadcrumb/skeleton primitives in a configured shadcn project because the review did not ask about baseline equivalents. The architect requires the common review habit while preserving product policy and stack applicability. The reported product audit is evidence for the request, not an independently rerun audit.

**Consequences:**
- `Component baseline` records the library/design system, location and constraints, or explicitly `none`. `Custom component policy` records the repo rule and authoritative approval record, or explicitly `n/a` with why no special gate applies. Blank/missing is unknown. `none` does not override another recorded repo policy; `n/a` does not waive ordinary review.
- Review actual UI/components/templates/dashboards, compare new/touched primitives with applicable library equivalents and flag duplication/policy violations under the existing severity contract with concrete refactors. A missing vendored primitive does not prove the library lacks it: check the applicable catalog/version or label that claim unverified. Backend-only/ML-only changes explicitly report no-UI applicability.
- Where approval is required, missing qualifying approval blocks the affected primitive. Cite explicit, attributable operator approval scoped to the repo/component or bounded approved set, recorded on the owning issue/PR or named repo record. Chat approval needs durable provenance. Agent proposals, vague claims, unsourced peer relays and a merge alone do not qualify; grandfathered sets qualify only in recorded scope.
- Distinguish baseline primitives from ordinary feature composition/wrappers; enforce a broader class only when the product records it. Material ambiguity is a bounded fork on the owning product issue, not a new global interpretation.
- Setup parsing/editing/regeneration preserves both fields, explicit none/n/a and unknown values. Check installation drift before updates; this implementation's preflight found canonical junctions with matching hashes for the existing inspected crucible entries. Their update path is canonical merge/pull; divergent copies elsewhere must be preserved and reconciled before reinstalling.

**Evidence:** [#328 issue and reported product examples](https://github.com/jerrodtuck/vilya/issues/328), [orch kickoff](https://github.com/jerrodtuck/vilya/issues/328#issuecomment-5973367521), [complete architect ruling](https://github.com/jerrodtuck/vilya/issues/328#issuecomment-5973370249), [implementation and verification receipt](https://github.com/jerrodtuck/vilya/issues/328#issuecomment-5973433181), PR #338. This records the bounded policy, not approval of any specific product component or a live product audit.

## 2026-10-03 — Single filing seat and durable seat handoffs (#326)

**Decision:** Retain exactly one named epic-child filing seat (`arch` or `orch`), and adopt host-specific seat resolution with issue-first decision requests and reply rereads, per the architect's [2026-10-03 ruling](https://github.com/jerrodtuck/vilya/issues/326#issuecomment-5973370071). The filing choice remains the [2026-08-01 lock](https://github.com/jerrodtuck/vilya/issues/326#issuecomment-5149229141).

**Options considered:**
1. Shared/implicit filing ownership — less kickoff detail, but the reported #326 incident produced duplicate child sets. Rejected; one named filer costs an explicit kickoff field and prior-child search.
2. Treat queued messages or Remote Control status as seat acknowledgement/presence — less durable recording, but the reported incidents include a ghost transport and an already-answered issue. Rejected; resolve the actual host directory, persist the request immediately, and reread the issue before escalation or ending work.
3. Add a global session registry or receipt API — extra machinery without an exposed cross-host contract. Rejected; use verified host capabilities and label unavailable capabilities unverified.

**Why:** Single ownership prevents competing child creation; durable issue questions and reply rereads distinguish unresolved decisions from transport uncertainty. The issue reports are historical evidence, not independently replayed incidents. Current Codex tool contracts support exact chat identity and authorized messages; they do not establish human read receipts. Claude directory behavior must be verified in its host, and Cursor capabilities remain verified or explicitly unverified.

**Consequences:** Update Planner decomposition, Architect, all three orch variants and worker handoffs. Unnamed/dual ownership stops filing until rewritten. Only the named filer searches open/closed prior children and reconciles existing links before creating missing children. Unanswered requests remain unconfirmed/pending; dependent implementation stops until the required ruling. Trusted human authorization and host confirmations still apply. No new registry, monitor or unattended-send promise. Source/render tests validate teaching; runtime message delivery is not claimed.

**Evidence:** [#326 kickoff](https://github.com/jerrodtuck/vilya/issues/326#issuecomment-5973367204), [filing lock](https://github.com/jerrodtuck/vilya/issues/326#issuecomment-5149229141), [host-specific amendment](https://github.com/jerrodtuck/vilya/issues/326#issuecomment-5973370071).

## 2026-10-03 — Approved Codex model operating policy — 2026-10-03

The operator requires the same role split as latest Fable planning followed by latest Sonnet implementation: use the current highest-capability OpenAI planning family for planning and the current balanced coding/workhorse family for spawned implementation chips. The functional OpenAI mapping recommended on 2026-10-03 is Astra for planning and Sol for implementation; this is a role mapping, not a claim of identical cross-vendor performance.

Current verified session availability: `gpt-6-astra` and `gpt-6.1-sol`. Recommended initial effort is high for each, configurable by the operator and validated against the runtime. Resolve the latest supported model in the chosen role family at session setup/dispatch and record the exact selection in issue artifacts/briefs. Do not invent a latest alias or silently fall back if unavailable; surface the limitation and retain explicit operator overrides. Do not automatically replace pinned choices mid-chip.

The preferred orch chat runs on the planning model and spawns implementation on the workhorse model. If the orch is currently on another model and cannot change its own model through exposed tools, delegate the planning stage to the chosen planning model, then record/review that output and spawn the implementation chip; no separate standing Planner chat is needed. Model override authorization and context-fork restrictions must be respected. The policy is configurable and must survive new model releases.

Sources: current session model/tool metadata (verified availability, not an end-to-end test); official model-selection guidance https://developers.openai.com/api/docs/guides/model-selection and model catalog https://developers.openai.com/api/docs/models (Astra highest capability, Sol balanced coding/work). The full Vilya recipe remains unverified until the required acceptance cycle is exercised.

**Attribution:** Mirrored from jerrodtuck’s [owning issue record](https://github.com/jerrodtuck/vilya/issues/329#issuecomment-5972773318), posted 2026-10-03T19:36:20Z. Evidence classes and runtime limitations are those of the source.

## 2026-10-03 — Seat messaging clarification — approved 2026-10-03

The operator explicitly authorizes Codex seats working on the same product board to message one another and reply, within their assigned roles. Include this standing human authorization in **each seat's own entry instructions**, not only in a central document or a peer message. The Codex orch owns planning; no standing Codex Planner seat is introduced.

Each applicable seat/worker entry must explain:
- Which exposed messaging mechanism applies: cross-chat seat communication versus parent/worker subagent communication; discover current tools rather than assume identical APIs.
- How to identify the correct counterpart by role, product board and repo, using the chat/agent identifier. Do not guess an ambiguous destination or contact unrelated product seats.
- Its standing permission to initiate and reply within that scope, including architect-to-orch direction handoffs, orch-to-architect design questions and worker reports/questions to the owning orch.
- A message does not change seat ownership, authorize implementation in the architect, grant operator decision/merge authority, or authorize creating a new sidebar chat. Preserve dispatch markers and priority rules.
- Decisions, scope amendments and completion evidence are recorded on the owning issue; messaging provides delivery and discussion. Verify substantive changes at the PR/merge gate.

Acceptance: both architect and orch can initiate and reply without repeated human permission prompts when their own trusted entry context contains this authorization. Applicable workers can communicate with the owning orch through their exposed tools. Verify destination selection and durable issue recording, while preserving role boundaries and scope.

**Attribution:** Mirrored from jerrodtuck’s [owning issue record](https://github.com/jerrodtuck/vilya/issues/329#issuecomment-5972758188), posted 2026-10-03T19:34:21Z. Evidence classes and runtime limitations are those of the source.

## 2026-10-03 — Approved scope expansion — 2026-10-03

The operator approved complete skill coverage and Codex-specific teaching in the architect chat ("ok, make it happening"). This expands the original scope; implementation remains orchestrator-owned.

- Audit **every shipped Vilya skill**, with a coverage table recording shared-compatible, Codex-adapted, other-host-only, or unsupported/deferred, plus the evidence and reason for each classification. Do not assume that adapting the chip and orch skills covers the remaining catalog.
- Adapt every host-dependent skill that is supported in this release, including planning/routing, dispatch, architect messaging, monitoring, worktree setup, review/crucible invocation, finish, merge and prune. Preserve shared architecture/quality contracts and existing Claude Code/Cursor behavior. Clearly explain other-host-only and deferred workflows, including the new Codex unattended backend outside this release.
- Provide complete Codex-specific site instructions: Setup, Orchestrator, chips, authorized seat messaging, recovery and Differences. Every skill detail page must identify Codex applicability and show its correct invocation, prerequisites and host-dependent behavior. Prefer shared pages with host-specific views; use separate Codex pages where the workflow materially differs. No blanket duplication of the catalog is required.
- Keep model choices configurable per operator and phase. Discover available models/reasoning settings from current capabilities, validate explicit overrides, preserve configured defaults when no override is authorized, and document how to change preferences. Do not bind the process to today's preferred model or infer permission to switch from a peer message.
- Cursor is a reference workflow, not proof of Codex parity. Verify capability claims per host; the claim that current Cursor cannot message between seats remains unverified and must not become teaching without evidence.

Acceptance adds: an exhaustive skill coverage table; no unclassified shipped skill; verified Codex discovery/invocation and appropriate workflow checks for adapted skills; complete linked Codex teaching; explicit unsupported/deferred boundaries; configurable model selection; and existing-host regression checks. The previously required full Codex cycle and interruption recovery remain required.

Record this approved expansion alongside the original ADR on the owning feature branch. The Vilya orchestrator is the single owner of implementation decomposition and dispatch.

**Attribution:** Mirrored from jerrodtuck’s [owning issue record](https://github.com/jerrodtuck/vilya/issues/329#issuecomment-5972645954), posted 2026-10-03T19:19:44Z. Evidence classes and runtime limitations are those of the source.

## 2026-10-03 — Codex desktop support with orchestrator-owned planning

**Decision:** Add Codex desktop as a first-class Vilya host. The Codex orch owns planning, optionally delegating to a selected-model subagent, then dispatches isolated implementation chips. No standing Codex Planner seat is required. Authorize architect ↔ orch messaging explicitly in each seat's operator-facing entry prompt. Decided by the operator, 2026-10-03: “lock scope.”

**Options considered:**
1. Reuse the Claude/Cursor seat machinery unchanged — cost: standing Planner overhead and host/tool assumptions that contradict the current Codex contracts.
2. **Codex-specific orchestration over shared board and worker contracts** — cost: a new orch adapter, capability-aware dispatch, installation and teaching updates, and end-to-end verification. Chosen.
3. Expand desktop, CLI and a Codex unattended backend together — cost: broader runtime, setup and recovery validation; deferred beyond this release.

**Why:** Verified direct reads show two-host site routing, a Claude-targeted installer default, `spawn_task` chip assumptions and universal standing-Planner language in VISION. Current session contracts verify model-selectable subagents, explicit worktree management and cross-chat messaging, but subagents share the workspace and chat messaging requires human authorization in each sending seat. Separate host machinery therefore fits the existing one-board principle better than pretending all desktops behave alike. The proposed end-to-end Codex recipe remains unverified until exercised.

**Consequences:** Implement the locked scope in the owning issue. Preserve other host workflows, board artifacts, seat boundaries and unattended eligibility. Record decisions and amendments durably on issues; messages do not grant operator authority. Validate planning, isolated implementation, amendment delivery, PR evidence, interruption recovery and worktree archival. Mirror this entry on the owning feature branch, not directly on master.

**Evidence:** Operator instructions in this architect session (2026-10-03); source paths and current tool-contract evidence listed in the owning issue; official worktree documentation https://learn.chatgpt.com/docs/environments/git-worktrees; prior ADR `2026-07-20 — One board, two desktops` (#281/#280), Planner ADR (#203), seat boundaries (#306/#308). This supersedes the universal Planner requirement for Codex desktop only.

**Attribution:** Mirrored from jerrodtuck’s [owning issue record](https://github.com/jerrodtuck/vilya/issues/329#issuecomment-5968209218), posted 2026-10-03T10:20:21Z. Evidence classes and runtime limitations are those of the source.

## 2026-07-22 — Desktop session titles + harden arch refuse-implement (#308)

**Decision:** (A) Standing seats on **Claude Code Desktop UI** title chats `<repo-short>-orch` /
`<repo-short>-arch` / `<repo-short>-plan` (`repo-short` = `gh repo view --json name -q .name` or
the leaf of `nameWithOwner`) so `mcp__ccd_session_mgmt` can find the right seat across desktops.
Host scope is locked to Desktop UI — **not** Claude Code CLI, **not** Cursor. Cursor orch may use
the same pattern for human scanning only; there is no `ccd_session_mgmt` on Cursor.
(B) Direction seats (`/vl-arch`, `/vl-plan`, `/vl-ask`) decline plain-language implement asks
("implement", "fix that now", edit product or Vilya skill files, "write the code") with a one-line
route to the owning orchestrator — same rhetorical force as the #306 seat-check, different trigger.
(decided by operator, 2026-07-22).

**Options considered:**
1. Rely on the existing Never "Implement" line alone — cost: the #308 incident happened with that
   line already present; an urgent operator ask overrode it the same way a slash-skill body overrode
   Never in #306 — rejected as sole control
2. **Desktop title house rule on CC standing seats + explicit refuse-implement in Never + Honesty
   bar on direction seats (chosen)** — cost: short skill-text additions + optional Differences
   one-liner + registry sync — chosen
3. A hard tool gate that blocks file edits outside chip/orch sessions — cost: no reliable
   cross-host "which seat is this session" runtime signal today — rejected (revisit if the
   incident recurs after this ADR)

**Why:** Failure museum — a 2026-07-22 `/vl-arch` session edited product masters and Vilya skills
in place when the operator said to implement/fix (later reverted). #306 closed wrong slash-skill
execution; it did not close plain-language implement asks. Separately, standing Desktop seats need
stable chat titles so `ccd_session_mgmt` can target orch/arch/plan across desktops.

**Consequences:**
- `/vl-orch-claude`, `/vl-arch`, `/vl-plan` gain a Desktop chat-title house rule at Seat /
  session start (`<repo-short>-{orch,arch,plan}`).
- `/vl-orch-cursor` gains an optional human-scanning title note only — no `ccd_session_mgmt`.
- `/vl-arch`, `/vl-plan`, `/vl-ask` gain refuse-implement clauses in Never + Honesty bar.
- Differences cross-session row note mentions the Desktop title pattern (thin).
- `npm run sync:skills` mirrors skill changes into the registry content.

**Evidence:** #308 (this fix); #306 seat-boundary ADR; 2026-07-22 arch-session implement drift
(reverted).

## 2026-07-21 — Seat boundary: refuse other seats' skills invoked in the wrong session (#306)

**Decision:** A slash-invoked skill that belongs to a different seat than the one this session is
seated as must be **declined**, not executed. Two mechanisms, both required: (1) a **Seat check**
preamble near the top of the three orchestrator-only operator skills — `/vl-merge-pr`,
`/vl-prune`, `/vl-chip` — that tells a non-orch session (`/vl-arch`, `/vl-plan`, `/vl-ask`, or
any seat that is not `/vl-orch-cursor` / `/vl-orch-claude`) to decline with a one-line route and
stop before reading further; (2) an explicit refusal clause in the seat skills themselves —
`/vl-arch`, `/vl-plan`, `/vl-ask` — stating that another seat's skill invoked here is declined
with a one-line routing answer, and that **seat doctrine wins over the invoked skill's body**. The
two orchestrator seats (`/vl-orch-cursor`, `/vl-orch-claude`) get a one-line reinforcement only, since
they already own merge/prune/chip. (decided by operator, 2026-07-21).

**Options considered:**
1. Rely on the seat's own Never list only (status quo) — cost: the #306 incident happened with
   a Never list already in place; the invoked skill's own body reads like a green light and can
   outrank it in practice — rejected as sole control
2. **Seat-check preamble on the orch-only skills + explicit refusal clause on the seat skills
   (chosen)** — cost: one short section per touched skill; registry mirror sync — chosen
3. A hook/gate that blocks slash-invoking a skill outside its declared seat — cost: no reliable
   cross-host signal for "which seat is this session," skills are plain markdown with no runtime
   enforcement hook today — rejected (revisit if the incident recurs after this ADR)

**Why:** Failure museum — a CITranslator `/vl-arch` session ran `/vl-merge-pr 148` and
`/vl-prune --apply` because the invoked skills' own instructions read like license to proceed,
overriding the seat's earlier Never list. Belt-and-suspenders closes the gap from both ends: the
orch-only skill refuses to be read as a green light by a non-orch seat, and the seat itself refuses
to execute a skill that belongs to another seat.

**Consequences:**
- `/vl-merge-pr`, `/vl-prune`, `/vl-chip` gain a "Seat check" section near the top (after companions,
  before the first working section) naming the #306 failure explicitly.
- `/vl-arch`, `/vl-plan`, `/vl-ask` gain a refusal clause in their Never/Honesty-bar sections.
- `/vl-orch-cursor`, `/vl-orch-claude` gain a one-line honesty-bar reinforcement (not bloated —
  they already own merge/prune/chip).
- `npm run sync:skills` mirrors these into the registry content.
- Considered and left alone: `/vl-finish-feature` — it is chip-owned close-out, not an
  orch-only operator skill, so it does not get the seat-check preamble.

**Evidence:** #306 (this fix); CITranslator incident report (`/vl-arch` session ran
`/vl-merge-pr 148` and `/vl-prune --apply`); prior seat-doctrine ADR `2026-07-21 — Seats return to
main clone after merge (#303)`.

## 2026-07-21 — Seats return to main clone after merge (#303)

**Decision:** `/vl-merge-pr` and the two orch seats (`/vl-orch-cursor`, `/vl-orch-claude`) must
**return to the repo's main clone** immediately after a successful squash-merge, or whenever the
session's workspace/cwd has drifted into a feature worktree — before the turn ends, and before
any further board/merge/prune/kickoff action. Cursor uses `move_agent_to_root`
(cursor-app-control MCP); Claude Code leaves the feature worktree / re-opens the main clone's
cwd. The existing "don't `git worktree remove` the tree you're standing in" warning stays as
belt-and-suspenders, not the primary control. (decided by operator, 2026-07-21).

**Options considered:**
1. Keep the warn-only text (say so if you're stuck in the worktree) — cost: relies on the agent
   noticing and reporting; #301 showed a merge-pr/orch session can just stay put until the
   operator catches it ← rejected as primary
2. **Mandatory return step in `/vl-merge-pr` §5 + house rule in both orch seats (chosen)** —
   cost: one explicit step per merge, small skill-text addition ← chosen
3. Automate via a hook/gate that refuses further orch tool calls until cwd equals the main clone
   — cost: no reliable cross-host "current cwd" signal to gate on; overbuilt for a discipline
   gap ← rejected (revisit if drift recurs after this ADR)

**Why:** Failure museum — after the #301 squash-merge, the orch session stayed in the
`301-worktreeinclude-shim` feature worktree until the operator manually caught it and called it
out. The seats already warned against deleting the tree they stand in, but nothing told them to
actively leave it. Returning is now mandatory: check main-clone-ness the moment merge succeeds,
restore before the turn ends, and only then do board verification and hand `/vl-prune` off from
the main clone.

**Consequences:**
- `/vl-merge-pr` §5 renamed "Return to main clone, then board + prune handoff"; honesty bar
  gains a "merged ≠ returned" line.
- `/vl-orch-cursor` and `/vl-orch-claude` Seat sections gain an explicit drift-restore house rule
  citing the same failure mode.
- `npm run sync:skills` mirrors these into the registry content.
- No change to `/vl-prune`'s own "never remove the tree you stand in" gate — this ADR fixes the
  step *before* prune, not prune itself.

**Evidence:** #301 (`301-worktreeinclude-shim` squash-merge — orch session stayed put until the
operator caught it); #303 (this fix); `cursor-app-control` MCP `move_agent_to_root` tool.

## 2026-07-21 — `.worktreeinclude` is the shared list; Cursor applies via shim (#301)

**Decision:** Repo-root `.worktreeinclude` is the **single declarative list** of gitignored files to copy into new worktrees. Claude Code keeps native support. Cursor does **not** read that file natively — Vilya ships `scripts/apply-worktreeinclude.(ps1|sh)` plus `.cursor/worktrees.json`, and `/vl-start-feature` / Cursor orch run the same script after bare `git worktree add`. Copy only (no symlinks). (decided by operator, 2026-07-21).

**Options considered:**
1. Dual inventories (`.worktreeinclude` + hand-maintained copy commands in `worktrees.json`) — cost: drift ← rejected
2. Symlinks into worktrees — cost: Windows privileges; chip edits hit the main secrets file ← rejected
3. **One `.worktreeinclude` + Cursor/orch adapter (chosen)** — cost: small committed shim; products copy scripts once ← chosen
4. User-level global script as source of truth — cost: not portable with the repo ← rejected

**Why:** Operators already know Claude's include file. Cursor's `worktrees.json` is imperative only; orch daytime trees use `git worktree add` and never run Cursor setup. One list + one adapter covers both desktops without a second inventory.

**Consequences:**
- Ship adapter scripts + `.cursor/worktrees.json` in Vilya; teach Setup / `/differences`.
- `/vl-start-feature` and Cursor orch must run the adapter after creating a worktree.
- Product repos adopt by copying the shim files and extending `.worktreeinclude` (e.g. `.env.local`).

**Evidence:** Operator plan 2026-07-21; Claude worktrees docs (`.worktreeinclude`); Cursor worktrees docs (`worktrees.json`); `/differences` row on gitignored copy.

## 2026-07-21 — Operator-chat voice: `/vl-adhd`, seats load it (#295)

**Decision:** Ship one Vilya skill `/vl-adhd` (ADHD kept in the slug), adapted from [ayghri/i-have-adhd](https://github.com/ayghri/i-have-adhd) (MIT, credit upstream). Operator-facing chat from orch / arch / plan / merge-pr follows it; those seats load/apply the skill — the operator does not invoke it in the normal path. Chip briefs, ADRs, kickoffs, and PR Verification stay long-form. (decided by operator, 2026-07-21).

**Options considered:**
1. Install upstream `/i-have-adhd` only (invoke yourself each session) — cost: easy to forget; not in Vilya install-skills; seats still essay ← rejected
2. Host-only always-apply (Cursor rule + CLAUDE.md) — cost: not shipped by Vilya; Claude/Cursor drift ← rejected as primary
3. **One `/vl-adhd` skill + seat honesty bars load it (chosen)** — cost: one new skill + short citations in seat honesty bars; registry mirror ← chosen
4. Heavier "Operator channel" + separate smoke-card product — cost: overbuilt for the ask ← rejected

**Why:** Operator wants ADHD-friendly voice baked into Vilya when agents talk *to them* (smoke handoffs, orch/arch/plan replies). Invoke-only fails when seats forget. Audience split keeps chip/board artifacts useful. Slug may keep `adhd` — clarity over euphemism for this personal Dev Loop.

**Consequences:**
- Add `skills/vl-adhd/SKILL.md` (+ registry content mirror).
- Honesty bars: `/vl-orch-claude`, `/vl-orch-cursor`, `/vl-arch`, `/vl-plan`, `/vl-merge-pr` (± `/vl-ask`) cite load `/vl-adhd` for operator chat.
- Operator slash-invokes only as fallback if a host skipped the load.
- `docs/DECISIONS.md` append lands on the owning feature branch with the implementation PR.

**Evidence:** Architect session 2026-07-21; operator lock ("other skills run it"); upstream https://github.com/ayghri/i-have-adhd; VISION "Written once, run anywhere" / skills carry mechanics.

## 2026-07-20 — Skill prefix hard-cut: `vilya-*` → `vl-*` (#289 / #280)

**Decision:** Hard-cut rename every Dev Loop skill so folder name, frontmatter `name`, and slash invoke are `vl-<rest>` (e.g. `/vl-chip`, `/vl-orch-cursor`, `/vl-crucible-nextjs`). Front door shortens further: `vilya-ask-vilya` → `vl-ask` (drop the redundant product token in the slug; display copy may still say “Ask Vilya”). Keep the git repo `jerrodtuck/vilya` and the Dev Loop / Vilya site brand. No dual-name aliases. (decided by operator, 2026-07-20).

**Options considered:**
1. Dual install / alias both `vilya-*` and `vl-*` — cost: teaching drift; install ambiguity ← rejected
2. **Hard-cut `vilya-*` → `vl-*` + front door `vl-ask` (chosen)** — cost: one-time sweep of skills, registry mirrors, site, tests, canon; operators re-run `install-skills` and remove stale `~/.claude/skills/vilya-*` junctions ← chosen
3. Keep `vilya-ask-vilya` → `vl-ask-vilya` only — cost: redundant “vilya” in the shortest front-door slug ← rejected

**Why:** Operator wants a shorter skill namespace. Slash browse still clusters under `/vl`; two letters instead of five. Front door `vl-ask` is the cold-read slug; product brand stays elsewhere.

**Consequences:**
- Live teaching surfaces (`skills/`, registry content, site prompts/tests, `GITHUB-PROJECTS.md`, specs status lines) use only `vl-*` invokes.
- Historical `changelog.d/` and older ADR archaeology may keep `vilya-*` names.
- After merge, re-run `scripts/install-skills.(ps1|sh)` and delete leftover `~/.claude/skills/vilya-*` junctions (rename breaks old junction targets; install leaves unmatched entries untouched).

**Evidence:** #289 (locked scope 2026-07-20); epic #280; prior prefix ADR `2026-07-19 — Prefix all Dev Loop skills with vilya-` (#257); seat rename ADR `2026-07-20 — Seat skill rename: orch / arch / plan` (#283).

## 2026-07-20 — Prune gated Cursor probe worktrees (#287 / #280)

**Decision:** `/vilya-prune` **does** clean gated Cursor probe leftovers under `.cursor/worktrees/<repo>/` when the folder matches `*-probe-*` / `bon-probe-*` / `model-switch-probe-*` **or** the branch is `probe/*`, using the same closed-out + clean + not-cwd gates as normal rows. Dry-run labels them `eligible (probe)`; `--apply` removes them (including scoped lock-holder kills). It still does **not** prune arbitrary Best-of-N / Parallel pools. (decided by operator, 2026-07-20).

**Options considered:**
1. Keep the total BoN carve-out (never touch Parallel / BoN trees) — cost: dogfood `probe/*` / `*-probe-*` leftovers pile forever ← rejected
2. **Gated probe patterns only (chosen)** — cost: teach the pattern + keep non-gated pools skipped ← chosen
3. Prune every Cursor worktree under `.cursor/worktrees/<repo>/` that is closed-out — cost: silent deletion of live BoN runs ← rejected

**Why:** Probe trees do not self-clean; the prior skill text treated all BoN-adjacent pools as off-limits. A narrow folder/branch gate removes leftovers without widening to live Task/BoN pools.

**Consequences:** Update `/vilya-prune` §3a + honesty bar; registry skill mirror; Setup prune note; orch prune cards; testable `isCursorProbeCandidate`. Claude `.claude/worktrees` rules unchanged.

**Evidence:** #287 (locked design 2026-07-20); epic #280; prior carve-out in `/vilya-prune` “Why this exists”; `#227` `--apply` kill auth still applies to eligible probe rows.

## 2026-07-20 — Seat skill rename: orch / arch / plan (#283 / #280)

**Decision:** Hard-cut rename of the four standing seat skills so folder name, frontmatter `name`, and slash invoke match short symmetric slugs: `vilya-orchestrator` → `vilya-orch-claude`, `vilya-orchestrator-cursor` → `vilya-orch-cursor`, `vilya-architect` → `vilya-arch`, `vilya-planner` → `vilya-plan`. Keep the `vilya-` prefix. No dual-name aliases, no submenu. (decided by operator, 2026-07-20).

**Options considered:**
1. Dual install / alias both old and new invokes — cost: teaching drift; install ambiguity ← rejected
2. **Hard-cut four-seat rename (chosen)** — cost: one-time sweep of skills, registry mirrors, site, tests, canon; operators re-run `install-skills` so `~/.claude/skills` junctions track new folder names ← chosen
3. Drop `vilya-` prefix for even shorter names — cost: slash-browse collision / lost cluster ← rejected

**Why:** Seat skills should read at a glance under `/vilya`. `orchestrator` vs `orchestrator-cursor` was asymmetric; orch / arch / plan clusters the seats the operator actually seats.

**Consequences:**
- Live teaching surfaces (`skills/`, registry content, site prompts/tests, `GITHUB-PROJECTS.md`) use only the new slugs.
- Historical `changelog.d/` pre-rename fragments may keep old names.
- After merge, re-run `scripts/install-skills.(ps1|sh)` so `~/.claude/skills` junctions point at the new folders (rename breaks old junction targets).
- Chip / start-feature / crucible / merge / prune names unchanged (follow-on if wanted).

**Evidence:** Epic #280; head #283; operator lock 2026-07-20; prior `vilya-*` rename ADRs (#257/#260).

## 2026-07-20 — One board, two desktops (#281 / #280; absorbs #271 Option A)

**Decision:** Teach **one board contract, two desktop chip backends** — same outcomes
(issue → Status → verify plan → PR → merge → prune), different host mechanisms. Do
**not** force Claude Code seat parity onto Cursor (standing Planner, silent worktree
isolation). Evidence class on matrix rows stays `confirmed` / `unverified`; new
2026-07-20 probe rows are `confirmed` only where Support or direct probe locked them.

| Concern | Claude Code | Cursor |
|---------|-------------|--------|
| Board + labels + verify routing | Shared — only durable cross-session channel | Shared |
| Planner for chip-flow | **Required** standing Fable `/vilya-planner` (no reliable mid-session plan→execute model switch) | **Optional** daytime — orch or in-session plan writes kickoff; enqueue `needs:plan` for Fable drain / night-shift / hard forks (**#271 Option A**) |
| Chip spawn | `spawn_task` → own worktree | Task / `best-of-n-runner` with **explicit worktree-first** ask (or CLI `--worktree`); BoN does **not** auto-isolate (Support 2026-07-20) |
| Plan→execute model split | Planner session (Fable) ≠ chip session (Sonnet) | Optional: two Tasks on the **same** worktree (e.g. Grok → Composer); **same model for both is valid** (`resume` keeps prior model) |
| Cloud / remote | Not the primary desktop chip path | Cloud Task = Linux VM — portable stacks OK; **not** Anduin/CygNet (Windows SDK + local CygNet) |
| Completion wake | Monitor tool | Mortal `notify_on_output` + issue completion comment (#270) |

**Options considered:**
1. Force Cursor into CC seat parity (standing Planner + assume BoN isolates) — cost: ops pain (#267/#270); false teaching; Support contradicted isolation ← rejected
2. **One board / two desktops teaching + ADR/canon (chosen)** — cost: site + docs; Cursor orch BoN recipe remains follow-on ← chosen
3. Cursor-only rewrite that drops CC Planner — cost: breaks CC chip-flow ← rejected

**Why:** Probes + Cursor Support (orch session `ab4276d0-…`, 2026-07-20) locked BoN worktree-first and optional daytime Planner. Shared board contracts must not fork; divergent machinery must be taught explicitly so operators do not borrow the other host’s seats.

**Consequences:**
- Site `/differences` is the teaching surface (host toggle story-first; matrix second).
- Canon paragraph in `GITHUB-PROJECTS.md` points here + `/differences`.
- Absorbs **#271 Option A** — Cursor daytime Planner optional; orch still required; `/vilya-planner` not deleted; night-shift still needs `plan:ready`.
- Cursor orch skill deep-links here for BoN/cloud/model-split detail (recipe follow-ons under #280).
- Does **not** rename `vilya-*` skills; does **not** make Architect a standing orch child.

**Evidence:** Epic #280; head #281; #271 Option A lock; Cursor Support BoN worktree note 2026-07-20; probes BoN-fail → cloud OK → BoN OK with worktree ask → Grok→Composer two-chip OK; prior Planner ADRs (#203/#255/#261/#270).

## 2026-07-19 — Orchestrator standing plan:ready poller (amends #203)

**Decision:** The orchestrator session owns a **standing completion poller** for Planner output — REST + host wake (`notify_on_output` on Cursor; Monitor tool on Claude Code), cadence ≥120s, wake when an open issue **gains** `plan:ready` (dedup on issue set / label transition). Same-turn per-enqueue board Monitor remains best practice but is **no longer the sole wake path**. Never monitor the Planner process/session. (decided by operator, 2026-07-19; motivated by ops: Planner intake poller works; orchestrator repeatedly skipped per-enqueue arm).

**Options considered:**
1. Louder teaching only (“enqueue = label + monitor, no exceptions”) — cost: cheap; still fails under load.
2. **Standing orchestrator `plan:ready` poller (chosen)** — cost: second standing watcher on orchestrator; REST/quota hygiene; skill + standing-orders amend ← chosen
3. Operator nag / status quo per-enqueue only — cost: operator babysits the seat.

**Why:** Twin of Planner intake (#255): the seat that needs the signal owns a structural wake. `notify_on_output` only wakes the arming session; board remains the handoff. Per-enqueue arming is easy to skip because labeling feels complete; chip dispatch’s “no exceptions” hammer does not transfer. Ops evidence: Planner standing intake works; orchestrator forgets Planner completion monitors.

**Consequences:**
- Amend orchestrator standing orders (Claude + Cursor cards), canon Planner paragraph, `/chip` only if it teaches enqueue, site Orchestrator prompts/tests.
- Keep: never watch Planner process; chip completion monitors still per-dispatch; Planner intake stays Planner-owned (#255).
- Softens #203 “when you enqueue, arm a board Monitor” from sole mechanism → standing poller required; per-enqueue arm optional reinforcement.
- `DECISIONS.md` append on owning feature branch.
- Cursor standing poller teaching includes re-arm / liveness (#270) — not set-and-forget.

**Evidence:** Operator lock Product Architect session 2026-07-19; ops report same day; prior `2026-07-19 — Planner loop… (#203)`; `#255` Planner intake Monitor ADR; Cursor REST + `notify_on_output` recipe; `#270` shell teardown.

## 2026-07-19 — Cursor tears down long-running monitor shells (#270)

**Decision:** Treat Cursor's reclaim/teardown of long-running background shells as a
**named host limit**. Orchestrator chip monitors, standing `plan:ready` pollers, and
Planner intake watchers that use `notify_on_output` are **mortal**: arm → assume mortal →
**re-arm** when the session notices death, after long idle gaps, or when an expected
signal is missing (one REST check, then re-arm if the shell is gone). Do **not** teach
arm-once-and-forget. Preserve the #267 complement: re-seed `last-seen` every tick; do
**not** kill/re-arm after every successful drain. Claude Code's Monitor tool path stays
host-specific — no false process-lifetime parity. (locked ops finding + Planner soft
fork A, 2026-07-19).

**Options considered:**
1. **Short ADR + skill/prompt/canon teach (chosen)** — cost: one DECISIONS row + cross-skill
   wording; durable across seats ← chosen
2. Teaching-only, no `DECISIONS.md` row — cost: lower; issue body easier to lose

**Why:** Ops saw a chip monitor for #259 armed then dead ~2 min (PID recycled, no wake).
Seats were treating "armed" as "alive." Naming teardown + re-arm duty stops that without
thrashing monitors every drain (#267).

**Consequences:** Canon (`GITHUB-PROJECTS.md`), `planner-flow` teardown section, Cursor
orchestrator standing orders (`CURSOR_DISPATCH_MONITOR` / `PLANNER_ORCH_DOCTRINE`),
`/vilya-chip` §3 Cursor row, Planner intake complement, Differences monitor row. Does not
fix Cursor itself; does not change ≥120s REST / no GraphQL hot path.

**Evidence:** #270 (locked finding + kickoff); #259 (monitor died mid-chip); #267
(persist-across-drains complement); #261 (standing orch `plan:ready` poller); #255
(Planner intake); prior `2026-07-19 — Cursor REST chip monitor` teaching (#223/#237).

## 2026-07-19 — Planner intake poller persists across drains (amends #255)

**Decision:** The Planner **intake** poller is armed once (session start / idle empty queue) and **left running across drains**. Do **not** kill/re-arm after every issue to reset `last-seen`. Each tick: fetch open `needs:plan` → compute gains vs `last-seen` → **always set `last-seen = current set`** (including empty) → wake only on gain; never re-announce the same standing set. Removals re-seed via the assignment; no process restart. Same lifecycle on Cursor (`notify_on_output`) and Claude Code (Monitor tool). (decided by operator from Planner ops, 2026-07-19).

**Options considered:**
1. Kill/re-arm after every drain to reset `last-seen` — cost: Windows `exit_code=4294967295` noise; watcher can die quietly; missed wakes (observed: #261 sat on `needs:plan` with no `PLANNER_INTAKE_WAKE`) ← rejected
2. **Persist one poller; re-seed `last-seen` every tick (chosen)** — cost: trivial recipe clarity; matches gain-only wake without process churn ← chosen

**Why:** Ops on standing Planner (`jerrodtuck/vilya`, Cursor): intentional `Stop-Process` looked like poller failure; a later watcher died (~95s) with no wake while work waited on the board. REST ≥120s + gain-only sentinel shape stays; only lifecycle/seeding changes.

**Consequences:**
- Update `/vilya-planner` skill intake section, registry mirror, Planner site standing-orders card; clarify `#255` / spec if they imply re-arm-as-restart.
- Optional honesty: host “error” after intentional kill ≠ intake failure — prefer never killing.
- Unchanged: no process/completion self-watch; orchestrator owns `plan:ready` completion (#261); cadence/REST-only; no auto-dispatch on wake.
- Host shell teardown / re-arm-when-dead is a separate amend (#270).

**Evidence:** Planner session ops report 2026-07-19 (draft to architect); prior `#255` intake Monitor ADR; issue #261 missed wake until manual notice; issue #267.

## 2026-07-19 — Planner intake Monitor for needs:plan wake (amends #203)

**Decision:** The standing Planner session owns an **intake** board poller in its own session — REST + host wake (`notify_on_output` on Cursor; Monitor tool on Claude Code), cadence ≥120s, wake only when the open `needs:plan` set gains an issue. Soften “Planner never arms monitors” to: never arm **process/completion** monitors on yourself; **intake** for your own queue is required. Orchestrator still arms only the **completion** board Monitor (`plan:ready` / kickoff) when enqueueing. Reject sibling-chat ping and “Planner as orchestrator subagent” as the default. (decided by operator, 2026-07-19; Cursor intake loop **tested** in-session the same day).

**Options considered:**
1. Operator / orchestrator nudge when queue was empty — cost: operator babysits a role seat; contradicts founding “skills carry mechanics.”
2. **Planner-owned intake Monitor (chosen)** — cost: second watcher per repo; REST/quota hygiene; amend #203 skill/prompt/spec wording ← chosen
3. Planner as orchestrator subagent — cost: reopens #203 cardinality; Claude Code `spawn_task` still has no model pin; Planner liveness tied to orchestrator; Cursor-only asymmetry if adopted there first.

**Why:** `notify_on_output` only wakes the session that armed the shell — sessions still do not message each other; the board remains the handoff. Without an intake alarm, “idle in session” is asleep until pinged. Cursor test confirmed the intake loop wakes on new `needs:plan` without operator typing. Completion watches stay orchestrator-owned so Planner is not treated as a chip.

**Consequences:**
- Amend `/vilya-planner` skill, `docs/specs/planner-flow.md`, Planner site standing-orders card, and any “never arm monitors” copy that forbids intake.
- This ADR supersedes the #203 clause that implied Planner never arms any monitor / only idles until pinged; does **not** supersede standing Fable Planner, labels, or orchestrator completion Monitor.
- Follow-on work ships via board issues (skill/spec/site + `DECISIONS.md` file append on the owning branch) — not from the architect session.
- Claude Code: same doctrine via Monitor tool (host mechanism already in chip/orchestrator canon).

**Evidence:** Operator lock in Product Architect session 2026-07-19; Cursor intake poller tested same day (wake on `needs:plan` without ping); prior entry `2026-07-19 — Planner loop for anytime plan≠execute (#203)`; `docs/specs/planner-flow.md`; VISION roles / “Humans decide; skills carry mechanics.”

## 2026-07-19 — Prefix all Dev Loop skills with `vilya-` (#257)

**Decision:** Every skill that ships from `jerrodtuck/vilya/skills/` is renamed so its folder name, frontmatter `name`, and slash invoke are `vilya-<skill>` (e.g. `/vilya-chip`, `/vilya-planner`, `/vilya-cursor-handoff`, `/vilya-crucible-nextjs`). Site pages, prompts, canon, install scripts, and cross-skill links update in the same effort. No nested `/vilya ` + space submenu — hosts expose flat skill names; typing `/vilya` filters by prefix. (decided by operator, 2026-07-19).

**Options considered:**
1. **Prefix every Dev Loop skill `vilya-` (chosen)** — cost: large rename across skills, registry mirrors, site/tests, docs, install links; longer crucible names; one clean namespace beside unrelated user-level skills ← chosen
2. Prefix seat skills only — cost: inconsistent; generic names (`chip`, `history`) still collide
3. Status quo short names — cost: no brand/namespace in a shared `~/.claude/skills` / `~/.cursor/skills` root

**Why:** Operator wants a clear product boundary in a crowded personal skills install. Cursor/Claude skill UX is flat search by name — `vilya-` is the practical “namespace” (prefix filter), not a two-level command tree (confirmed: no `/vilya ` submenu; nested folders only organize disk, invoke name stays the leaf folder).

**Consequences:**
- Hard cut rename (no dual-invoke shim unless a host later documents aliases — unverified; do not promise).
- Epic covers skills + content mirrors + install scripts + **all teaching surfaces** (role pages, Setup, Differences, Overview, Ask Vilya, skill detail links).
- Operator re-runs install / refreshes symlinks after merge so user-level dirs match.
- Unrelated skills (Cloudflare, Railway, etc.) stay unprefixed.

**Evidence:** Operator lock in Product Architect session 2026-07-19; Cursor docs — skill name = folder containing `SKILL.md`, `/` search by name, nested category folders do not create slash namespaces; prior direction option (1) in same session. Children: #258 (skills + install), #259 (site/prompts), #260 (docs/canon).

## 2026-07-19 — Investigate-first hard-stop marking split (#239)

**Decision:** Canonize Anduin's investigate → findings + options on the issue → **hard stop** →
operator pick → implement pattern for execute-time unknowns. **Daytime / attended** marks the gate
with an explicit **Investigate-first / hard-stop** section in the kickoff (non-negotiable stop;
no auto-pick). **Unattended / night-shift** mid-run forks keep **`needs:decision`** + Blocked.
Does not replace Planner for ordinary `plan:ready` issues. (locked in #239 kickoff, 2026-07-19).

**Options considered:**
1. **`needs:decision` only** for every fork — cost: daytime boards look Blocked while the
   operator is live in chat; conflates unattended stop with attended wait.
2. **Kickoff section only** — cost: night-shift eligibility / chain-promote cannot see a prose
   section; unattended loops would wait forever or guess.
3. **Split (chosen):** daytime kickoff section + unattended `needs:decision` — cost: two marks
   to teach; clear per mode.

**Why:** Chips talk themselves into "findings clearly favor X" unless the stop is named
non-negotiable in the brief. Label `needs:decision` stays the machine-readable unattended brake;
the kickoff section is the daytime chip-brief brake.

**Consequences:** `/chip` §2a, `/start-feature` §4, `/planner` kickoff shape, night-shift
unattended consult, orchestrator/planner site cards. REST monitor recipe (#237) unchanged.

**Evidence:** #239 (issue + kickoff); Anduin #228 working pattern.

## 2026-07-19 — Night-shift chain promote via native blocked-by (#214)

**Decision:** Product repos run an event-driven `chain-promote` workflow on `issues: closed` that reads GitHub **native blocked-by**. When all blockers of a dependent are closed and the dependent carries `night-shift:chain` and `plan:ready` (and is not `needs:decision` / epic), apply `night-shift:ready` and drop `night-shift:chain`. Night-shift skill stays eligibility-only. Vilya owns canon + template; each product repo owns the live workflow + backfill. (decided by operator in architect session, 2026-07-19).

**Options considered:**
1. Prompt-only: night-shift promotes `night-shift:chain` successors at preflight — cost: 2am-only, agent judgment, misses daytime merges.
2. Promote workflow + body-text `Blocked-by:` convention — cost: deterministic but invented schema.
3. **Promote workflow + native blocked-by** — cost: GraphQL + backfill; real graph, board-visible ← chosen

**Why:** The stall is missing promotion after close/merge, not missing intelligence in the overnight agent. Native relationships beat prose; keeping night-shift dumb preserves "same daytime chain." `plan:ready` gate preserves Planner (#203).

**Consequences:** Canon label `night-shift:chain`; template `docs/project-tracking/templates/chain-promote.yml`; skill/site teach prep (blocked-by + chain label) via #216. Anduin (and other product boards) chip the live workflow + backfill separately. Expectation: one chain link per merge cycle. Spec: `docs/specs/chain-promote.md` (#217).

**Evidence:** #214 (ADR comment + locked rules, 2026-07-19); live stall (successor unlabeled after blocker merge); night-shift skill pick loop + never merges; #203 Planner eligibility (`night-shift:ready` ∧ `plan:ready`); #215 (canon + template); prior entry `2026-07-19 — Planner loop for anytime plan≠execute (#203)`.

## 2026-07-19 — `/prune --apply` implies scoped lock-holder kills (#227)

**Decision:** `/prune --apply` **implies** kill of lock-holder processes for **eligible** rows only — `--apply` is the authorization; no second operator ask. Dry-run previews `would kill PID … for <path>` and never kills. (decided by operator in architect session, 2026-07-19).

**Options considered:**
1. Status quo (always ask before kill) — cost: friction after every sticky Cursor `cursor-agent-worker` leftover
2. **`--apply` implies scoped kill on eligible rows** — cost: stronger consent semantics on one flag; must keep eligibility + path-scoped PID matching ← chosen
3. Second flag `--kill-locks` — cost: easy to forget; reintroduces two-step consent

**Why:** Operator already treated `/prune --accept` / apply intent as kill auth in practice; a sticky Cursor worker after merge is the motivating case. Eligibility gates + cmdline-must-name-this-worktree keep the blast radius narrow. A separate `--kill-locks` flag recreates the friction Option 2 removes.

**Consequences:** Rewrite `/prune` §5a + honesty bar; sync registry skill mirror, orchestrator prune/MERGE prompt cards, `/merge-pr` handoff, Setup prune note. Still forbidden: dry-run kills, killing processes that do not name the target path, machine-wide kills, skipping eligibility to force-delete.

**Evidence:** #227 (decision body + kickoff); prior doctrine in `2026-07-12-prune-agent-worker-lock` changelog (superseded for `--apply` only); Cursor sticky `cursor-agent-worker` after merge (motivating case).

## 2026-07-19 — Planner loop for anytime plan≠execute (#203)

**Decision:** Introduce an anytime **Planner** loop (one session per repo, launched on Fable) that turns `needs:plan` into `plan:ready` with kickoff + verify plan on the issue. Orchestrator + chips stay on Sonnet (`settings.local.json`). Daytime may chip without `plan:ready` when the issue is already clear. Night-shift requires `plan:ready` ∧ `night-shift:ready` (rename from `auto:ready`). Operator + orchestrator prep night-shift by running Planner before the unattended window. Orchestrator arms a **board Monitor** for `plan:ready` (and/or the plan kickoff comment) when enqueueing — not a process/session monitor on Planner. (decided by operator in architect session, 2026-07-19).

**Options considered:**
1. Keep #89 story (orchestrator `/model` Fable plans, chips Sonnet execute) — cost: orchestrator is not the real planner in practice; Fable spent on board ops; claim false on Claude Code chip flow.
2. Invert pairing (Fable chips, Sonnet orchestrator) — cost: every chip burns Fable API after promo window.
3. **Planner session + labels (`needs:plan` / `plan:ready`); rename `auto:ready` → `night-shift:ready`** — cost: major flow change (page, skills, canon, VISION) ← chosen
4. `spawn_task` plan-chips for Fable — cost: **rejected** — `spawn_task` has no model param; both chips inherit the file model.
5. Night-shift same soft skip as daytime — cost: unattended invents scope; rejected in favor of requiring `plan:ready` overnight.
6. Planner inside the night-shift Actions job — cost: one-model Actions; deferred.

**Why:** Plan≠execute needs a session whose model we can pin. On Claude Code that is a dedicated Planner session (`claude --model fable`), not `spawn_task` and not the thin orchestrator. Labels keep night-shift’s “safe unattended” signal separate from “has a plan.” Daytime keeps an attended escape hatch; night-shift does not. Board Monitor on the issue (not the Planner process) matches chip doctrine with a different completion signal.

**Consequences:** Full correct-flow epic #203 (spec, VISION, canon, sync-labels, `/planner` skill + page, orchestrator/chip/night-shift updates, Setup/Differences). Supersedes the #89 “chip flow already is the split / orchestrator plans” teaching. Product repos must migrate `auto:ready` → `night-shift:ready`. Docs land via #204; labels/skills/site via #205–#209.

**Evidence:** #203 (ADR comment + clarification on board Monitor / standing drain, 2026-07-19); #89 (prior claim); Differences/Setup copy (orchestrator-as-planner); chip skill (root-cause in chip, not orchestrator); Claude Code model-config / Differences note (`spawn_task` has no model param, tested 2026-07-17); VISION “no second methodology” (night-shift consumes daytime chain output); spec `docs/specs/planner-flow.md` via #204.

## 2026-07-18 — Crucible variants: narrow the shared-core claim to core prompt + severity contract; stack-adapt the straggler examples (#175)

**Decision:** Option A — adapt crucible-fastapi's and crucible-ml's SOLID / structural-non-negotiables **examples** to their own stacks (rules unchanged — the same move crucible-blazor and crucible-django already embody), adapt crucible-fastapi's brownfield examples to FastAPI flavor, and write all five variant headers to state the precise, hash-verifiable claim: **byte-identical core = the core prompt + the severity/reporting contract**; four stack-tuned pieces = the two stack sections, the SOLID/non-negotiables examples, and the brownfield clause's examples (decided by the operator, 2026-07-18).

**Options considered:**
1. **A — stack-adapt the stragglers; narrow the identity claim** — cost: touches method-block content in fastapi/ml (rules unchanged, examples re-flavored) ← chosen
2. B — neutralize: rewrite SOLID + non-negotiables in all five to stack-neutral, byte-identical text so the issue's dictated "three varying sections" header becomes true — cost: deletes blazor's and django's deliberate stack-tuned examples (built that way in their own PRs), touches all five method cores — largest blast radius, loses teaching value.
3. C — minimal: fastapi brownfield fix + follow-up issue for the fastapi/ml SOLID debris — cost: the header description stays false for fastapi/ml until the follow-up lands; the epic-closer truthfulness sweep ships knowingly incomplete.

**Why:** the fork comment's hash table (issue #175, 2026-07-18) showed the issue's premise was false: only the core prompt (`e91f1535`) and the severity/reporting contract (`707d8a67`) are byte-identical across the five shipped variants — SOLID and structural non-negotiables were already three-way stack-adapted, with fastapi and ml carrying unadapted **React** examples inside Python skills ("`as any`", "valid props", one-implementation *hooks*). A is the same fix class as the issue's own item 2, completes the truthfulness sweep in one pass, and every header claim it writes is verifiable by section-extraction hash. B and C rejected: B deletes deliberate stack-tuning, C ships a knowingly false header.

**Consequences:** every variant header's identity claim is hash-verifiable; the "shared method core" contract is now precisely defined as **core prompt + severity/reporting contract**; the byte-identity acceptance gate for crucible PRs covers exactly those two subsections; future variants must adapt the SOLID/non-negotiables examples and the brownfield examples on creation, never inherit another stack's text.

**Evidence:** #175 (fork comment with hash table, 2026-07-18 18:14; operator decision comment, 2026-07-18); orchestrator scope-sync comment on #175 widening item 1 to all five variants; parent epic #160; shipped variants at `83ec04f` (#166 crucible-nextjs, #170 crucible-ml, #173 crucible-django, #174 crucible-fastapi).

## 2026-07-18 — Tagline final form: generalized eyebrow, enumerate elsewhere (#164)

**Decision:** Option A — generalize the eyebrow to `SOLID · VSA · per-stack crucible reviews · Claude Code + Cursor` and move dialect enumeration to surfaces that scale: the Overview callout's tier sentence and the live /skills page (decided by the operator, 2026-07-18).

**Options considered:**
1. **Option A — generalized eyebrow, enumerate elsewhere** — cost: the eyebrow stops name-dropping Bulletproof React ← chosen
2. Option B — tiered enumeration in the eyebrow (`SOLID · Frontend: Next.js · Blazor · Backend: FastAPI · Django · ML · Claude Code + Cursor`) — cost: long now, longer with dialect six; drops the dialect names (Bulletproof, VSA) that #158 just added, or becomes two lines; every new crucible reopens the issue.
3. Option C — hybrid, one flagship pairing (`SOLID · VSA · crucible reviews from Bulletproof React to ML · Claude Code + Cursor`) — cost: "from X to Y" reads as marketing; picks favorites among dialects.

**Why:** At five dialects across two tiers (frontend: Next.js, Blazor · backend/Python: FastAPI, Django, ML) enumeration outgrew an eyebrow (#164 body). The Skills page already enumerates every crucible variant live from `skills/` — the truthful, zero-maintenance list — so the header doesn't have to. The #158 `site-tagline` shared-constant hoist is the enabling seam: one edit propagated the new eyebrow to both pages (proven in PR #178).

**Consequences:** The header is dialect-count-invariant — future crucible variants ship with **zero header edits**; enumeration lives only on surfaces that scale (the Overview callout's tier sentence linking /skills, and the live /skills page). Option B remains a one-line swap in `site-tagline.ts` if ever overruled. This entry is a backfill via #180: PR #178 merged before the /adr brief addition on #164 landed (same timing class as the #162/#163 amendments).

**Evidence:** #164 body (options + costs) and its decision comment (operator, 2026-07-18); shipped via PR #178 (`0b4c3b6`); enabling seam: #158 shared-constant hoist.

## 2026-07-18 — Architect cardinality: one architect per product board; one orchestrator per repo (#148)

**Decision:** One architect seat per **product board**, spanning that product's repos and no other product's; exactly one orchestrator per **repo**. The "one architect, all repos" rule shipped by the #132/#133/#135 copy is overruled (decided by the operator in the architect session, 2026-07-18).

**Options considered:**
1. One global architect across all products (the shipped copy) — cost: direction context is deep and product-local, and the architect's own working state (VISION, DECISIONS, specs, the board) is repo/board-local — the same state-locality argument that pins the orchestrator to one repo.
2. **One architect per product board, spanning that product's repos** — cost: a copy fix across the site plus this entry; preserves #132's original "spans multiple repos" intent (a product may span repos) while fixing the overreach ← chosen
3. Per-repo architect — cost: fragments direction within a product, the one thing the seat exists to keep whole.

**Why:** The original rule conflated process coherence across products (Vilya-the-system's job — canon + skills) with direction coherence (product-local). Live evidence: `architect-anduin` runs correctly as a separate product's seat. Partially supersedes `2026-07-18 — Architect flow epic (#132)`: its Fork C deliverables (home cardinality panel + Architect-page aside) shipped the overreaching copy this decision corrects.

**Consequences:** Site copy fix on the #148 branch (Architect aside, home cardinality diagram + lead, Product Architect card ¶1, cardinality sentence appended to both orchestrator role cards); VISION.md v2 (#142) already carries the corrected rule — v2 landed, not v1; this entry rides the fix branch per one-writer.

**Evidence:** #148 issue body (the ADR mirror, issue-first — recorded there by the operator before this append, so no re-mirror comment) and its two authored-copy comments; VISION v2 via PR #149 (`e609489`); overruled copy via PRs #138 (`ebc34f8`) / #139 (`ec4b10f`).

## 2026-07-18 — Architect flow epic (#132): orchestrator route, shared FlowMap, cardinality story, serial dispatch

**Decision:** All three fork recommendations approved as stated, plus a sequencing amendment: rename `/flows` → `/orchestrator` with a permanent redirect (Fork A → 2), generalize `FlowsMap` into a props-driven shared component (Fork B → 2), cardinality statement + diagram on home with the full why on the Architect page's aside (Fork C → 2), and dispatch the sub-issues serially **#134 → #133 → #135** (decided by the operator, 2026-07-18).

**Options considered:**
- **Fork A — orchestrator page URL:** (1) keep `/flows`, relabel nav only — cost: permanent URL/content mismatch; (2) **rename route to `/orchestrator` + permanent `/flows → /orchestrator` redirect — cost: one redirect entry + internal-link fixes ← chosen**; (3) `/flows` as a role index page — cost: an extra page nobody asked for, deeper URLs.
- **Fork B — Architect page map:** (1) duplicate the flows slice into `features/architect/` — cost: two hand-authored SVG geometries to maintain forever; (2) **generalize `FlowsMap` to take nodes/flows/geometry/prompts as props (one shared component, two data modules) — cost: one refactor touching the existing page ← chosen**; (3) static diagram — cost: cheapest, but breaks role-page parity.
- **Fork C — cardinality illustration placement:** (1) home only — cost: Architect page misses the full why; (2) **statement + small diagram on home, full explanation on the Architect page's aside slot — cost: two touch points ← chosen**; (3) Architect page only — cost: home fails to represent the new flow.
- **Sequencing:** the epic proposed "B and C independent of A"; amended to serial **#134 → #133 → #135** — cost: no parallel dispatch for this epic.

**Why:** A2 makes the URL say what the page is while external links keep working; the orchestrator's fact-check corrected the internal-link estimate from three files to **five** (`setup-view.tsx`, `shared/ui/board-strip.tsx`, `overview-view.tsx`, `night-shift-view.tsx`, `night-agent-map.tsx`). B2 rides an existing seam — `flows-map.tsx` already read everything from modules — so one refactor halves future maintenance versus two hand-authored geometries. C2 mirrors the orchestrator page's aside structure (same slot as orchestrator-modes), keeping the two role pages parallel. Serial sequencing: all three sub-issues touch `site-nav.tsx`, and #135's home cards need `/architect` (exists only after #133) and the renamed orchestrator route (settled by #134) — serial dispatch avoids three-way nav rebases.

**Consequences:** Shipped in the decided order as PRs #137 (`f8fc042`), #138 (`ebc34f8`), #139 (`ec4b10f`), all merged 2026-07-18; `/flows` now 308-redirects permanently. `FlowMap`/`PromptList`/`CopyButton` live in `shared/ui` — future role pages reuse them instead of duplicating. Post-merge visual smoke is owed (tracked in a dedicated Verifying issue), and a scan-widening follow-up was filed from #135's smoke (the whitespace-swallowing bug class extends beyond `</code>` to other inline tags).

**Evidence:** #132 body (fork options + costs, as-built survey 2026-07-17) and its decision comment (2026-07-18); epic-complete comment on #132 (PR outcomes, gate results); commits `f8fc042`/`ebc34f8`/`ec4b10f`. Precedent: the one-orchestrator-per-repo rationale behind Fork C rests on the documented cross-edit collision rule (canon `GITHUB-PROJECTS.md` shared-files table) — no dated prior entries existed; this is DECISIONS.md's first entry.
