// #452: the retired page is gone, so no navigation item or link may point at it.
import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const src = path.resolve(__dirname, "..");
const RETIRED_ROUTE = ["", ["night", "shift"].join("-")].join("/");

describe("retired route", () => {
  it("has no page, navigation item or link (failure: a dead link on the site)", () => {
    const files = readdirSync(src, { recursive: true, encoding: "utf8" }).filter((f) => /\.tsx?$/.test(f));
    expect(files.length).toBeGreaterThan(50);
    const linking = files.filter((f) =>
      new RegExp(`["'\`(]${RETIRED_ROUTE}(?![-\\w])`).test(readFileSync(path.join(src, f), "utf8")),
    );
    expect(linking).toEqual([]);
    expect(readdirSync(path.join(src, "app"))).not.toContain(RETIRED_ROUTE.slice(1));
  });
});
