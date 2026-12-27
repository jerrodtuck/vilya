// Feature slice: setup — the local folder name and the two lines a repository carries (#435).

export const DEFAULT_LOCAL_FOLDER = "local";

export const LOCAL_FILES_RULE_URL =
  "https://github.com/jerrodtuck/vilya/blob/master/skills/vl-handoff/references/local-files.md";

/**
 * Folder name from the optional `Local folder` config value, without the
 * backticks and outer slashes of the config cell. Empty gives the default.
 */
export function localFolderName(value: string): string {
  const name = value
    .trim()
    .replace(/`/g, "")
    .replace(/\\/g, "/")
    .replace(/^(\.?\/)+/, "")
    .replace(/\/+$/, "");
  return name === "" ? DEFAULT_LOCAL_FOLDER : name;
}

export interface LocalFolderLineSet {
  /** Line for the repository's `.gitignore`. */
  gitignoreLine: string;
  /** Pointer line for the agent instruction file (`AGENTS.md`, `CLAUDE.md`). */
  pointerLine: string;
}

/** The two lines of a repository, with the configured folder name. */
export function localFolderLines(value: string): LocalFolderLineSet {
  const name = localFolderName(value);
  return {
    gitignoreLine: `/${name}/`,
    pointerLine: `Local files that do not belong in git go in ${name}/ of the main clone, never in a worktree. Rule: ${LOCAL_FILES_RULE_URL}`,
  };
}
