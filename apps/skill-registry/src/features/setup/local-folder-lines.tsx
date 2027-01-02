// Feature slice: setup — shows the two local-folder lines a repository carries (#435).
import { CopyButton } from "@/shared/ui/copy-button";
import { localFolderLines } from "./local-folder";

export function LocalFolderLines({ localFolder }: { localFolder: string }) {
  const { gitignoreLine, pointerLine } = localFolderLines(localFolder);

  return (
    <section aria-labelledby="gp-local-folder-lines">
      <h3 className="gph3" id="gp-local-folder-lines">
        Local folder lines
      </h3>
      <p className="muted" style={{ lineHeight: 1.55 }}>
        Each repository has these two lines. Sessions put local files that do
        not belong in git into this folder of the main clone. Add a line through
        a normal PR if the repository does not have it.
      </p>

      <div className="gprow">
        <span className="gplabel" style={{ margin: 0, flex: 1 }}>
          Line for <code>.gitignore</code>
        </span>
        <CopyButton text={gitignoreLine} />
      </div>
      <pre className="gpout">{gitignoreLine}</pre>

      <div className="gprow">
        <span className="gplabel" style={{ margin: 0, flex: 1 }}>
          Line for <code>AGENTS.md</code> and <code>CLAUDE.md</code>
        </span>
        <CopyButton text={pointerLine} />
      </div>
      <pre className="gpout">{pointerLine}</pre>
    </section>
  );
}
