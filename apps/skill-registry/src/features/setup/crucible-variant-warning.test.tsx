import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { CrucibleVariantWarning } from "./crucible-variant-warning";

const render = (value: string, field = "crucibleVariant") =>
  renderToStaticMarkup(<CrucibleVariantWarning field={field} value={value} />);

describe("Crucible variant warning (#481)", () => {
  it.each([
    "`vl-crucible-go` (a small command: exempt from the slice rules)",
    "`vl-crucible-go` and `vl-crucible-python`",
    "none",
  ])("warns for %s", (value) => {
    const html = render(value);
    expect(html).toContain('role="status"');
    expect(html).toContain("holds the variant name only");
  });

  it("stays silent for one variant, a blank row and another field", () => {
    expect(render("vl-crucible-nextjs")).toBe("");
    expect(render("`vl-crucible-go`")).toBe("");
    expect(render("")).toBe("");
    expect(render("exempt", "stack")).toBe("");
  });
});
