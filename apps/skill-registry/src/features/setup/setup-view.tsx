import { UpdateSkills } from "@/shared/ui/update-skills";
// Feature slice: setup — install + per-repo guide (server component).
import { Suspense } from "react";
import { SkillDownload } from "./skill-download";
import { BoardGuide } from "./board-guide";
import { GithubProjectsTool } from "./github-projects-tool";
import { MigrationConfigGuide } from "./migration-config-guide";
import { loadGithubProjectsTemplate } from "./load-github-projects-template";
import { AUTONOMY_LABELS } from "./plan-execute-routing";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { PlanExecuteSection } from "./plan-execute-section";
import { PlatformToggle } from "./platform-toggle";
import { Steps, type SetupStep } from "./setup-steps";

const [needsPlan, planReady, needsDecision, needsOperator, handoffPending] = AUTONOMY_LABELS;

const STEPS: SetupStep[] = [
  {
    text: (
      <>
        Add <code>docs/project-tracking/GITHUB-PROJECTS.md</code> to the repo —{" "}
        <b>config only</b>, plus a pointer to the process canon.
      </>
    ),
    sub: (
      <>
        owner · repo · project # · project id · status field + option ids ·
        stack · crucible variant · test command · default branch · your{" "}
        <code>area:*</code> labels — use <b>Regenerate GITHUB-PROJECTS.md</b>{" "}
        below (paste the old full copy or fill the short form; the output is
        the slim format). Process — chains, labels model, PR conventions — is{" "}
        <b>not</b>{" "}
        copied per repo: it lives once, in Vilya&apos;s canonical file.
      </>
    ),
  },
  {
    text: (
      <>
        Create the <b>GitHub Project</b> (one per product) and enable its
        board.
      </>
    ),
  },
  {
    text: (
      <>
        Grab the id fields in one shot:
        <pre style={{ margin: "6px 0 0" }}>
          {`gh project field-list <n> --owner <owner> --format json \\
  --jq '.fields[] | select(.name=="Status") | {id, options: [.options[] | {name, id}]}'`}
        </pre>
      </>
    ),
  },
  {
    text: (
      <>
        <b>Sync labels</b> + add this repo&apos;s <code>area:*</code> slice
        labels.
      </>
    ),
  },
  {
    text: (
      <>
        Board <b>Workflows</b>: auto-add · Item added→Todo · closed→Done · PR
        merged→Done · auto-add sub-issues · reopened→In Progress.
      </>
    ),
  },
  {
    text: (
      <>
        Add the autonomy labels: <code>{needsPlan}</code> (enqueue for the host Planner; Codex uses $vl-plan-codex),{" "}
        <code>{planReady}</code> (kickoff + verify plan on the issue),{" "}
        <code>{needsDecision}</code> (the loop sets this at a fork),{" "}
        <code>{needsOperator}</code> (an operator answer or action is open; other work continues),{" "}
        and <code>{handoffPending}</code> (a marked handoff waits for the orchestrator).
      </>
    ),
  },
];

const CHIP_STEPS: SetupStep[] = [
  {
    text: (
      <>
        <b>Know the report loop</b> — chip completion reports arrive as{" "}
        <b>issue comments</b> via <code>gh</code> (already allowed in chips —
        no prompt, attended or not), and the orchestrator picks them up with a{" "}
        <b>monitor armed in the same turn as the dispatch</b>.
      </>
    ),
    sub: (
      <>
        Mechanism differs by host: <b>Claude Code</b> arms the{" "}
        <b>Monitor tool</b>; <b>Cursor</b> arms a background shell with{" "}
        <code>notify_on_output</code> on <b>REST</b> (
        <code>pulls?head=</code> + issue comments at ≥120s, wake only on
        change — never <code>gh pr list</code> /{" "}
        <code>gh project item-list</code> / GraphQL on the hot path). The
        forbidden pattern is an <b>exit-only</b>
        {" "}
        background shell watch loop, not Cursor&apos;s notify watcher. There
        is no permission rule to add:{" "}
        <code>mcp__ccd_session_mgmt__send_message</code>{" "}
        <b>always prompts for confirmation by product contract</b> — an allow
        rule does not silence it (directly tested twice). It exists for
        attended cross-session handoffs, one approval click each — never an
        unattended report channel.
      </>
    ),
  },
  {
    text: (
      <>
        Enable <b>&quot;Auto-archive on PR close&quot;</b> (Claude Code
        Desktop settings) — when a session notices its PR closed, it archives,
        stopping the process and releasing its worktree hold. This is{" "}
        <b>best-effort</b>: it usually fires at PR close, but an idle session
        that never refreshes its PR state can be missed entirely. Archive
        stale finished sessions manually (or via{" "}
        <code>archive_session</code>); periodic <code>/vl-prune --apply</code>{" "}
        remains the backstop that reconciles everything regardless.
      </>
    ),
    sub: (
      <>
        Timing property: archive fires at <b>PR close</b>, so pre-merge smoke
        run from the chip&apos;s worktree or session card is unaffected.
      </>
    ),
  },
  {
    text: (
      <>
        <b>Prune periodically</b> — auto-archive does not remove the worktree
        folder or the local branch. Run <code>/vl-prune</code>{" "}
        (dry-run) → <code>/vl-prune --apply</code>{" "}
        after a merge batch, not per merge.
      </>
    ),
    sub: (
      <>
        The session-liveness gate makes this safe: live / non-archived
        sessions are skipped automatically. On eligible rows,{" "}
        <code>--apply</code> also authorizes scoped kills of lock holders
        whose cmdline names that worktree (dry-run only previews). Scope also
        includes gated Cursor probe trees (
        <code>probe/*</code>, <code>*-probe-*</code>) when closed-out — not
        arbitrary BoN / Parallel pools.
      </>
    ),
  },
];

export function SetupView() {
  const canonMarkdown = loadGithubProjectsTemplate();

  return (
    <>
      <div className="eyebrow">Install once, add a config per repo</div>
      <h1>Setup</h1>
      <p className="lead">
        The model: skills live at the <b>user level</b>{" "}
        (installed once, shared across every project); the only thing each repo
        carries is one config file. That&apos;s what all the generalization
        work bought — skills with
        no hardcoded repo details can live anywhere and adapt at runtime.
      </p>
      <UpdateSkills setup />

      <div className="split">
        <div className="lvl global">
          <h3>◆ User level — the skills</h3>
          <p>
            Every skill, installed once in your global skills dir. Same
            folder for every project. Update in one place.
          </p>
        </div>
        <div className="lvl repo">
          <h3>◆ Project level — the config</h3>
          <p>
            Each repo carries only{" "}
            <code>docs/project-tracking/GITHUB-PROJECTS.md</code> — owner,
            project #, ids, stack, labels, test command, crucible variant.
            Config only; process is canonical in Vilya. The single seam.
          </p>
        </div>
      </div>

      <h2>Install the skills — pick your tool</h2>
      <Suspense fallback={<p>Loading desktop setup…</p>}><PlatformToggle /></Suspense>

      <div className="note">
        <b>Claude Code + Cursor share their install root.</b>{" "}
        The frontmatter that matters is shared, and Cursor scans{" "}
        <code>~/.claude/skills</code> itself — so{" "}
        <code>scripts/install-skills.(sh|ps1)</code> links each{" "}
        <code>skills/&lt;name&gt;</code> (the source of truth) into that single
        directory as a junction/symlink, and both tools pick it up. Run it{" "}
        <b>once per machine</b>. Existing links reflect changes after{" "}
        <code>git pull</code>. Existing copies from the old
        copy mode are migrated automatically. Installing to{" "}
        <code>~/.cursor/skills</code>{" "}
        as well would double-list every skill in Cursor&apos;s slash menu.
      </div>

      <BoardGuide />

      <h2>Per-repo setup (one-time)</h2>
      <Steps steps={STEPS} />

      <h2>Regenerate GITHUB-PROJECTS.md</h2>
      <GithubProjectsTool canonMarkdown={canonMarkdown} />
      <MigrationConfigGuide />

      <Suspense fallback={<p>Loading download recipe…</p>}><SkillDownload /></Suspense>

      <h2>How skills find the config at runtime</h2>
      <p className="muted">
        Because skills are global, they don&apos;t use a relative path — they
        resolve the repo root, then read the config:
      </p>
      <pre>{`root=$(git rev-parse --show-toplevel)
cat "$root/docs/project-tracking/GITHUB-PROJECTS.md"`}</pre>

      <div className="note teal">
        <b>Pick your stack.</b> Blazor/.NET repo → install{" "}
        <code>vl-crucible-blazor</code>, test command <code>dotnet test</code>.
        Next.js repo → <code>vl-crucible-nextjs</code>, test command{" "}
        <code>npm test &amp;&amp; npm run build</code>. General Python packages,
        CLI tools, automation and jobs → <code>vl-crucible-python</code>.
        FastAPI, Django and ML projects → their matching{" "}
        <code>vl-crucible-fastapi</code>, <code>vl-crucible-django</code> or{" "}
        <code>vl-crucible-ml</code>. Go repo → <code>vl-crucible-go</code>, test
        command <code>go test ./...</code>. Select one variant per repo. Record it and the
        actual test command (for example <code>pytest</code>) in the config block.
      </div>

      <p>Codex model routing is in the host-specific setup above; the following model/Planner instructions apply to Claude Code and Cursor.</p>
      <PlanExecuteSection />

      <h2>Claude Code / Cursor background sessions — one-time setup</h2>
      <p>Codex uses the host-specific setup above and the <a href="/orch?host=codex">Codex lifecycle cards</a>.</p>
      <p className="muted">
        One contract to know (completion reports as issue comments + a
        same-turn dispatch monitor) and two Claude Code Desktop switches
        (auto-archive, prune). Cursor uses the same report contract with a
        REST + <code>notify_on_output</code> watcher instead of the Monitor
        tool — see the first step. Worktrees release on merge; cleanup
        collapses to a quick periodic prune.
      </p>
      <Steps steps={CHIP_STEPS} />

      <h2>Shared files across worktrees</h2>
      <p className="muted" style={{ lineHeight: 1.55 }}>
        Product <code>GITHUB-PROJECTS.md</code> is <b>read-only on feature
        branches</b> unless the issue is about changing config. Specs carry{" "}
        <code>Created</code> / <code>Last updated</code> dates.{" "}
        <code>DECISIONS.md</code>{" "}
        is append-newest-at-top — grep to read, do not load end-to-end. Full
        table lives in the process canon (Vilya&apos;s{" "}
        <code>GITHUB-PROJECTS.md</code>), not in product config files.
      </p>
      <p className="muted" style={{ lineHeight: 1.55, marginTop: 12 }}>
        <b>Gitignored locals (.env, settings, SDK drops):</b> list paths once in
        repo-root <code>.worktreeinclude</code> (gitignore syntax; only ignored
        matches copy). Claude Code copies them natively. Cursor applies the{" "}
        <b>same file</b> via <code>scripts/apply-worktreeinclude</code> wired
        from <code>.cursor/worktrees.json</code>; orch daytime trees also run
        that script after <code>git worktree add</code> (
        <code>/vl-start-feature</code>). Product repos copy the shim from Vilya
        once, then only extend <code>.worktreeinclude</code>. Details:{" "}
        <a href="/differences">Differences</a>.
      </p>

      <div className="note" style={{ marginTop: 16 }}>
        Unattended work needs no per-repo setup. Give the orch a{" "}
        <a href={OPERATOR_GRANT_URL} target="_blank" rel="noreferrer">
          timed operator grant
        </a>{" "}
        in its own chat. A timed grant ends at its stated time or when you revoke
        it. In Claude Code, type <code>/vl-grant</code> there to see the options.
      </div>

      <div className="pagefoot">
        Not started with VSA? Don&apos;t rewrite — add the slice folder, route
        new work through slices, migrate the rest as an Epic. The Crucible
        review runs in brownfield mode. See <a href="/orch">Orch</a>.
      </div>
    </>
  );
}
