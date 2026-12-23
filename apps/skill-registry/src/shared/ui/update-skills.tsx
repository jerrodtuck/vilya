import Link from "next/link";
import { CopyButton } from "./copy-button";

export function UpdateSkills({ setup = false }: { setup?: boolean }) {
  return (
    <aside className="callout" id="update-skills">
      <h2>Update all Vilya skills</h2>
      <p>Run once per machine from any project. Open a fresh session afterward.</p>
      <p>Codex{" "}<code>$vl-update</code>{" "}<CopyButton text="$vl-update" /></p>
      <p>Claude Code or Cursor{" "}<code>/vl-update</code>{" "}<CopyButton text="/vl-update" /></p>
      {setup ? (
        <>
          <p>With Git and Node.js 18+, the updater fast-forwards your linked Vilya
            checkout on <code>master</code> and links new skills. It preserves
            conflicting copies and leaves your project alone.</p>
          <p><b>Missing the command?</b> For an older linked install, run these commands
            in your Vilya clone on <code>master</code>, then open a fresh session.</p>
          <pre>{`git pull --ff-only
node skills/vl-update/update.cjs`}</pre>
          <p>For a custom installation, append <code>--root &quot;absolute path to your skills directory&quot;</code> to
            the second command. For a first install, choose your tool below.</p>
        </>
      ) : <Link href="/setup#update-skills">Missing the command? Set up updates</Link>}
    </aside>
  );
}
