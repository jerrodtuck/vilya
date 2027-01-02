// #500: the published vl-lab skill holds no value of one lab.
// Text check kept for safety (#506): no value of one lab in a public file.
import assert from "node:assert/strict";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const read = (path) => readFileSync(join(root, path), "utf8");
const skill = "skills/vl-lab";
const copy = "apps/skill-registry/content/skills/vl-lab";
const engine = `${skill}/resources/test-vm`;
const example = `${engine}/lab-slots.example.json`;
const filesBelow = (path) =>
  readdirSync(join(root, path), { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => join(entry.parentPath, entry.name));
const prose = () => filesBelow(skill).filter((file) => file.endsWith(".md"));

const guid = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi;
const exampleGuid = /^00000000-0000-4000-8000-0000000000\d{2}$/;

test("the skill and its site copy publish no lab settings file", () => {
  for (const folder of [skill, copy]) {
    const found = filesBelow(folder).filter((file) => /[\\/]lab-slots\.json$/.test(file));
    assert.deepEqual(found, [], folder);
  }
  assert.ok(existsSync(join(root, example)), "the example file");
});

test("the example file holds example values only", () => {
  const data = JSON.parse(read(example));
  assert.equal(data.host_id, "EXAMPLE-HOST");
  for (const slot of data.slots) {
    for (const key of ["vm_id", "baseline_checkpoint_id"]) assert.match(slot[key], exampleGuid, key);
    assert.match(slot.vm_name, /^example-/);
    assert.match(slot.baseline_checkpoint_name, /^example-/);
    assert.match(slot.guest_computer_name, /^EXAMPLE-/);
  }
});

test("each ID in the skill text and the example has the example form", () => {
  for (const file of [...prose(), join(root, example)]) {
    for (const id of readFileSync(file, "utf8").match(guid) ?? []) {
      assert.match(id, exampleGuid, file);
    }
  }
});

test("the skill text names no slot set and no name prefix of one lab", () => {
  for (const file of prose()) {
    const text = readFileSync(file, "utf8");
    assert.doesNotMatch(text, /slots 01 and 02/i, file);
    assert.doesNotMatch(text, /-Slot \d\d/, file);
    assert.doesNotMatch(text, /narya-lab-/, file);
  }
});


test("the runbook holds no lab value", () => {
  const runbook = read("docs/lab/RUNBOOK.md");
  assert.doesNotMatch(runbook, new RegExp(guid.source, "i"));
  assert.doesNotMatch(runbook, /\d\s*GB\b/, "no free-space number of one host");
  assert.doesNotMatch(runbook, /-Slot \d/, "no slot number of one lab");
});

test("the lab example and scripts hold no ID, and the engine holds no settings file", () => {
  for (const file of ["Invoke-LabTest.ps1", "LabTest.Cycle.ps1", "Test-TestVmLabTest.ps1", "Test-TestVmInstallerExample.ps1", "examples/installer/scenario.ps1"]) {
    const text = read(`${engine}/${file}`);
    assert.doesNotMatch(text, new RegExp(guid.source, "i"), file);
    assert.doesNotMatch(text, /PSScriptRoot\s+'lab-slots\.json'/, file);
  }
  assert.equal(existsSync(join(root, engine, "lab-slots.json")), false);
});
