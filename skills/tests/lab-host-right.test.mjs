// #414: a lab cycle needs the Hyper-V Administrators right, not elevation. The operator reset still needs elevation.
// These are source checks. They do not prove a live run on a slot.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const read = path => readFileSync(join(repo, path), 'utf8');
const skill = 'skills/vl-lab/SKILL.md';
const adapters = ['claude-code', 'codex', 'cursor'].map(host => `skills/vl-lab/references/${host}.md`);
const guide = 'skills/vl-lab/resources/test-vm/README.md';
const runbook = 'docs/lab/RUNBOOK.md';

// The old rule, in the forms that the skill, the guide, the runbook and the host adapters used.
const cycleNeedsElevation = [
  /Use elevated Windows PowerShell/i,
  /(one|an) (appropriately )?(authorized )?elevated( Windows PowerShell 5\.1)? session (for|covers|per)/i,
  /Each cycle needs one elevated/i,
  /Run entries from an elevated/i,
  /in one elevated session/i,
  /one-command with one UAC prompt|as one command with one UAC prompt/i,
  /only through an authorized elevated host route/i,
];

test('no text says that a lab cycle needs an elevated session', () => {
  for (const path of [skill, ...adapters, guide, runbook]) {
    for (const old of cycleNeedsElevation) assert.doesNotMatch(read(path), old, path);
  }
});

test('the skill, the guide and each host adapter name the host right', () => {
  for (const path of [skill, ...adapters, guide, runbook]) assert.match(read(path), /Hyper-V Administrators/, path);
  assert.match(read(skill), /Elevation is not necessary\./);
});

test('the operator reset text keeps elevation', () => {
  assert.match(read(skill), /Only the operator runs it, directly at an interactive elevated Windows PowerShell console\./);
  assert.match(read(skill), /The command refuses without elevation/);
  assert.match(read(guide), /# Operator only, at an interactive elevated Windows PowerShell console/);
  assert.match(read(runbook), /Only the operator runs it, at an interactive elevated Windows PowerShell console/);
});
