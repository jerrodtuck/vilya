// #500: the published vl-lab skill holds no value of one lab.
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

// #436: the network of a slot is a setting of one lab, so the example holds example values only.
test("the example file shows one slot with a network and one without", () => {
  const data = JSON.parse(read(example));
  assert.deepEqual(data.slots.map((slot) => slot.network?.switch_name), ["example-lab-switch", undefined]);
  assert.deepEqual(data.internet_probe_targets, ["1.1.1.1:443", "8.8.8.8:443"]);
});

test("the skill says that a networked run writes outside the guest and needs an approval", () => {
  const text = read(`${skill}/SKILL.md`).replace(/\s+/g, " ");
  assert.ok(text.includes("The rollback does not undo those writes: the product cleans up."));
  assert.ok(text.includes("Each networked run needs the operator's approval."));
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

test("the skill and the guide say who changes the settings file", () => {
  const rule =
    "Only the operator changes the settings file, or a lab session in a turn where the operator is present and named the change.";
  for (const path of [`${skill}/SKILL.md`, `${engine}/README.md`]) {
    const text = read(path);
    assert.ok(text.includes(rule), path);
    assert.ok(text.includes("A worker or a chip never writes it."), path);
  }
});

test("the GitHub limit sentence of both orchestrators names no product", () => {
  for (const name of ["vl-orch-claude", "vl-orch-cursor"]) {
    const text = read(`skills/${name}/SKILL.md`).replace(/\r/g, "");
    const line = text.split("\n").find((entry) => entry.includes("share its GraphQL limit"));
    assert.equal(
      line,
      "All orchestrators that use one GitHub account share its GraphQL limit: board Status moves are",
      name,
    );
    assert.doesNotMatch(text, /Anduin \+ Vilya/, name);
  }
});
