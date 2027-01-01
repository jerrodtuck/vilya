// Feature slice: setup — warns when the Crucible variant row names more than one variant (#481).
export function CrucibleVariantWarning({
  field,
  value,
}: {
  field: string;
  value: string;
}) {
  if (field !== "crucibleVariant") return null;
  if ((value.match(/vl-crucible-[a-z]+/g) ?? []).length < 2) return null;

  return (
    <span role="alert" className="muted" style={{ gridColumn: "-2 / -1" }}>
      This row names more than one crucible. Select one variant per repo and
      enter its name only.
    </span>
  );
}
