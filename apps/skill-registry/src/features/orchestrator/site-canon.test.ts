// #492: the site text must not contradict the canon on unattended work and on the crucible.
import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { expect, it } from "vitest";

const features = path.resolve(import.meta.dirname, "..");
// The Setup generator uses `vl-crucible-<stack>` as the placeholder value of the Crucible variant row.
const generator = "setup/github-projects-generate.ts";
const sources = readdirSync(features, { recursive: true, encoding: "utf8" })
  .map((file) => file.replaceAll("\\", "/"))
  .filter((file) => /\.tsx?$/.test(file) && !/\.test\.tsx?$/.test(file))
  .map((file) => ({ file, text: readFileSync(path.join(features, file), "utf8").replace(/\s+/g, " ") }));

it("reads the feature sources", () => {
  expect(sources.map((source) => source.file)).toContain("orchestrator/prompts.ts");
});

it("does not say that unattended work has one way", () => {
  const oneWay = /unattended work[^.]{0,40}\bone way\b|\bone way\b[^.]{0,40}unattended work/i;
  expect(sources.filter((source) => oneWay.test(source.text)).map((source) => source.file)).toEqual([]);
});

it("does not select the crucible by the stack, as text or as HTML", () => {
  const byStack = /vl-crucible-(<|&lt;|\{)/;
  expect(
    sources.filter((source) => source.file !== generator && byStack.test(source.text)).map((source) => source.file),
  ).toEqual([]);
});
