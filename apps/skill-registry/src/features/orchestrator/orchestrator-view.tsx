// Feature slice: orchestrator — page composition (server component). The
// host toggle + map + path + prompt library live in OrchHostPanel (client).
import { SKILL_INVOKES } from "../../shared/skills/invokes";
import Link from "next/link";
import { Fragment, Suspense } from "react";
import { BoardStrip } from "@/shared/ui/board-strip";
import { OPERATOR_GRANT_URL } from "@/shared/ui/operator-grant";
import { SITE_TAGLINE } from "@/shared/ui/site-tagline";
import { OrchHostPanel } from "./orch-host-panel";

// The words of the vl-grant skill description. A test compares them with the skill file.
const GRANT_COMMANDS = [
  ["/vl-grant", "Show the options. No grant."],
  ["/vl-grant for TIME: PARTS", "Grant for this long."],
  ["/vl-grant until TIME: PARTS", "Grant until then."],
  ["/vl-grant status", "Show the grant."],
  ["/vl-grant revoke", "End the grant."],
  ["/vl-grant revoke PARTS", "End some parts."],
] as const;

const GRANT_PARTS = ["dispatch", "accept", "merge", "decisions", "all"] as const;

export function OperatorGrantPanel() {
  return (
    <div className="panel" style={{ marginTop: 16 }}>
      <div className="kicker">Unattended work</div>
      <h3>The timed operator grant</h3>
      <p className="muted" style={{ margin: "6px 0 0", lineHeight: 1.55 }}>
        A timed grant is one of the three ways to do unattended work, each to
        the orchestrator. The other two are a grant with no stated time and a
        standing merge authorization. You give the timed grant in the
        orch&apos;s own chat, name its parts (dispatch, PR acceptance, merge,
        decisions) and state the time. A timed grant ends at that time or when
        you revoke it. A grant with no stated time covers merge only and ends
        at your next message. Read the{" "}
        <a href={OPERATOR_GRANT_URL} target="_blank" rel="noreferrer">
          operator grant rule
        </a>{" "}
        before you give one.
      </p>
      <div className="md">
        <table>
          <thead>
            <tr>
              <th scope="col">Command</th>
              <th scope="col">Result</th>
            </tr>
          </thead>
          <tbody>
            {GRANT_COMMANDS.map(([command, result]) => (
              <tr key={command}>
                <td>
                  <code>{command}</code>
                </td>
                <td>{result}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="muted" style={{ margin: 0, lineHeight: 1.55 }}>
        <code>PARTS</code>:{" "}
        {GRANT_PARTS.map((part, i) => (
          <Fragment key={part}>
            {i > 0 ? ", " : ""}
            <code>{part}</code>
          </Fragment>
        ))}
        . On Claude Code, <code>/vl-grant</code> gives a grant only when you
        type it yourself. On Codex and Cursor, the{" "}
        <Link href="/skills/vl-grant">vl-grant skill</Link> gives no grant; it
        shows an example message for you to send.
      </p>
      <ul className="muted" style={{ margin: "8px 0 0", lineHeight: 1.55 }}>
        <li>
          With the decision part, the Architect rules on a direction or
          architecture fork during a grant.
        </li>
        <li>
          The merge part covers a PR of each merge routing. A PR can merge
          before you look at it or before its live check. The report lists
          each one.
        </li>
        <li>Fixed gates exist, and no grant covers them.</li>
        <li>
          Where the row <code>Merge deploys to production</code> is{" "}
          <code>yes</code> or blank, the merge part covers less, and a covered
          merge starts a production deploy with no person present. With{" "}
          <code>yes — never under a grant</code>, each merge waits for you.
        </li>
      </ul>
    </div>
  );
}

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

      <OperatorGrantPanel />

      <div className="pagefoot">
        Skills read every repo-specific value (owner · project # · ids ·{" "}
        <b>stack</b> · <b>test command</b> · <code>area:*</code>{" "}
        labels) from
        that repo&apos;s <code>GITHUB-PROJECTS.md</code>. Drop the process
        skills + the crucible that the <b>Crucible variant</b>{" "}
        row of the Repo config names into any repo
        and the whole loop works. &nbsp;·&nbsp; Instruments:{" "}
        <b>
          /vl-start-feature · the Crucible variant skill · /vl-finish-feature ·
          /vl-merge-pr · /vl-update-docs · /vl-history
        </b>{" "}
        over the GitHub Projects board.
      </div>
    </>
  );
}
