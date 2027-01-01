// Feature slice: setup — one row of the config checklist: its value, or the input that fills it.
import type { configChecklist } from "./github-projects-config";
import { STACK_PRESETS } from "./github-projects-defaults";
import { CrucibleVariantWarning } from "./crucible-variant-warning";

export function ChecklistRow({
  item,
  draft,
  suggestion,
  policyField,
  onSet,
}: {
  item: ReturnType<typeof configChecklist>[number];
  draft: string | undefined;
  suggestion: string;
  policyField: boolean;
  onSet: (value: string) => void;
}) {
  const showInput = policyField || item.status === "missing" || draft !== undefined;
  const showStackPicks = item.key === "stack" && showInput;
  const showSuggest =
    showInput &&
    suggestion !== "" &&
    (draft ?? "") !== suggestion &&
    item.status === "missing";

  return (
    <li className={item.status}>
      <span className="gpmark">
        {item.status === "kept" ? "✓" : "·"}
      </span>
      <span className="gplab">{item.label}</span>
      <span className="gpval">
        {showInput ? (
          <span className="gpedit">
            <input
              className="gpinline"
              value={draft ?? (policyField ? item.value : "")}
              onChange={(e) => onSet(e.target.value)}
              placeholder={suggestion || "type value"}
              list={showStackPicks ? "gp-stack-presets" : undefined}
              aria-label={item.label}
              spellCheck={false}
            />
            {showStackPicks ? (
              <span className="gpsugs">
                {STACK_PRESETS.map((p) => (
                  <button
                    key={p.stack}
                    type="button"
                    className="gpsug"
                    onClick={() => onSet(p.stack)}
                  >
                    {p.stack}
                  </button>
                ))}
              </span>
            ) : null}
            {showSuggest ? (
              <button
                type="button"
                className="gpsug"
                onClick={() => onSet(suggestion)}
              >
                use {suggestion.length > 42
                  ? `${suggestion.slice(0, 40)}…`
                  : suggestion}
              </button>
            ) : null}
          </span>
        ) : (
          item.value
        )}
      </span>
      <CrucibleVariantWarning field={item.key} value={draft ?? item.value} />
    </li>
  );
}
