// Feature slice: setup — warns when the Crucible variant row is not one variant name (#481).
export function CrucibleVariantWarning({
  field,
  value,
}: {
  field: string;
  value: string;
}) {
  if (field !== "crucibleVariant") return null;
  const name = value.trim().replace(/^`(.*)`$/, "$1");
  if (name === "" || /^vl-crucible-[a-z]+$/.test(name)) return null;

  return (
    <span role="status" className="muted" style={{ gridColumn: "-2 / -1" }}>
      This row holds the variant name only, such as{" "}
      <code>vl-crucible-nextjs</code>. Select one variant per repo.
    </span>
  );
}
