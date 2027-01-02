// #414: a lab cycle needs no elevation; the operator reset still needs it.
// Text check kept for safety (#506): the operator reset stays operator-only and elevated.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const repo = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const read = path => readFileSync(join(repo, path), 'utf8');

test('the operator reset text keeps operator-only and elevation', () => {
  const skill = read('skills/vl-lab/SKILL.md');
  assert.match(skill, /Only the operator runs it, directly at an interactive elevated Windows PowerShell console\./);
  assert.match(skill, /The command refuses without elevation/);
  assert.match(read('skills/vl-lab/resources/test-vm/README.md'), /# Operator only, at an interactive elevated Windows PowerShell console/);
  assert.match(read('docs/lab/RUNBOOK.md'), /Only the operator runs it, at an interactive elevated Windows PowerShell console/);
});
