// Feature slice: orchestrator — page composition (server component). The
// host toggle + map + path + prompt library live in OrchHostPanel (client).
import { SKILL_INVOKES } from "../../shared/skills/invokes";
import Link from "next/link";
import { Suspense } from "react";
import { BoardStrip } from "@/shared/ui/board-strip";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { SITE_TAGLINE } from "@/shared/ui/site-tagline";
import { OrchHostPanel } from "./orch-host-panel";

export function OrchestratorView() {
  return (
    <>
      <header>
        <div className="eyebrow">{SITE_TAGLINE}</div>
        <h1>
          <span className="you">You</span> are the orch
        </h1>
        <p className="lead">
          <b>Orchestrator</b> is the seat/job — dispatch, monitor, merge, prune.{" "}
          <code>/vl-orch-claude</code>, <code>/vl-orch-cursor</code> and <code>{SKILL_INVOKES.orchestratorCodex}</code> are
          which desktop skill. Pick your host below; the skills are your
          instruments. Everything reports into one shared state: the GitHub
          Projects board. Click a <b>flow</b> to light its path, or click any{" "}
          <b>node</b> to see what that skill does.
        </p>
        <div style={{ marginTop: 14 }}>
          <Link className="setupbtn" href="/setup">
            Per-project setup
          </Link>
        </div>
      </header>

      <BoardStrip
        hint={
          <>
            Every skill reads its repo/project/label values from that
            repo&apos;s <code>GITHUB-PROJECTS.md</code> config block — one file
            per repo, skills stay generic.{" "}
            <b>Blocked</b> holds design forks; <b>Verifying</b> is for
            live-only confirmation after merge.
          </>
        }
      />

      <Suspense fallback={<p className="muted">Loading orch desktop…</p>}>
        <OrchHostPanel />
      </Suspense>

      <div className="panel" style={{ marginTop: 16 }}>
        <div className="kicker">Unattended work</div>
        <h3>The timed operator grant</h3>
        <p className="muted" style={{ margin: "6px 0 0", lineHeight: 1.55 }}>
          This is the one way to do unattended work. You give the grant in the
          orch&apos;s own chat, name its parts (dispatch, PR acceptance, merge,
          decisions) and state the time. A timed grant ends at that time or when
          you revoke it. A grant with no stated time covers merge only and ends
          at your next message. Read the{" "}
          <a href={OPERATOR_GRANT_URL} target="_blank" rel="noreferrer">
            operator grant rule
          </a>{" "}
          before you give one.
        </p>
      </div>

      <div className="pagefoot">
        Skills read every repo-specific value (owner · project # · ids ·{" "}
        <b>stack</b> · <b>test command</b> · <code>area:*</code>{" "}
        labels) from
        that repo&apos;s <code>GITHUB-PROJECTS.md</code>. Drop the process
        skills + the matching <code>vl-crucible-&lt;stack&gt;</code>{" "}
        into any repo
        and the whole loop works. &nbsp;·&nbsp; Instruments:{" "}
        <b>
          /vl-start-feature · /vl-crucible-{"{blazor,nextjs}"} · /vl-finish-feature ·
          /vl-merge-pr · /vl-update-docs · /vl-history
        </b>{" "}
        over the GitHub Projects board.
      </div>
    </>
  );
}
