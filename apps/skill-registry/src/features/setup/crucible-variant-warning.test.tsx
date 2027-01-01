import { describe, expect, it } from "vitest";
import { renderToStaticMarkup } from "react-dom/server";
import { CrucibleVariantWarning } from "./crucible-variant-warning";

const render = (value: string, field = "crucibleVariant") =>
  renderToStaticMarkup(<CrucibleVariantWarning field={field} value={value} />);

describe("Crucible variant warning (#481)", () => {
  it("warns when the row names two variants", () => {
    const html = render("`vl-crucible-go` and `vl-crucible-python`");
    expect(html).toContain('role="alert"');
    expect(html).toContain("enter its name only");
  });

  it("stays silent for one variant, a blank row and another field", () => {
    expect(render("vl-crucible-nextjs")).toBe("");
    expect(render("")).toBe("");
    expect(render("vl-crucible-go vl-crucible-python", "stack")).toBe("");
  });
});
