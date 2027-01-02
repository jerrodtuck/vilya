// #452: night-shift is retired. The timed operator grant is the one way to do
// unattended work. These tests stop a later edit from bringing the old flow back.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const tracked = execFileSync('git', ['ls-files', '-z'], { cwd: root, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 })
  .split('\0').filter(Boolean).filter(f => fs.existsSync(path.join(root, f)));
const RETIRED = /night[-_ ]?shift|chain[-_ ]?promote|night[-_ ]?agent/i;

// History by design. New files here are records of their time.
const HISTORY_FOLDER = 'docs/project-tracking/changelog.d/';
// Exact paths only, each with its reason. A new match in any other file fails.
const HISTORY_FILES = new Map([
  ['docs/DECISIONS.md', 'append-only decision record'],
  ['docs/specs/chain-promote.md', 'retired spec with a status line'],
  ['docs/specs/night-agent-viz.md', 'retired spec with a status line'],
  ['HANDOFF.md', 'frozen historical snapshot'],
  ['scripts/evaluation/context.mjs', 'replays pinned old commits'],
  ['scripts/evaluation/contract-proof.mjs', 'replays pinned old commits'],
  ['scripts/evaluation/workflow.mjs', 'replays pinned old commits'],
  ['apps/skill-registry/src/features/evaluation/snapshot.mjs', 'validates published replay evidence'],
  ['apps/skill-registry/src/features/evaluation/workflow-contract.mjs', 'gate ids of pinned old commits'],
  ['skills/tests/night-shift-retired.test.mjs', 'this test'],
]);

test('only history names the retired flow (failure: a later edit teaches night-shift again)', () => {
  const found = tracked.filter(f => !f.startsWith(HISTORY_FOLDER) && !HISTORY_FILES.has(f))
    .flatMap(f => (RETIRED.test(f) ? [f] : read(f).split('\n')
      .flatMap((line, i) => (RETIRED.test(line) ? [`${f}:${i + 1}`] : []))));
  assert.deepEqual(found, []);
});

test('each retired spec says that it is retired (failure: a reader follows an old spec)', () => {
  for (const spec of ['docs/specs/chain-promote.md', 'docs/specs/night-agent-viz.md']) {
    assert.match(read(spec).split('\n').slice(0, 5).join('\n'), /Status: retired by #452/, spec);
  }
});

test('no skill folder or link for the retired skill (failure: a dead link in an installed skill)', () => {
  assert.ok(!fs.existsSync(path.join(root, 'skills/vl-night-shift')));
  for (const file of tracked.filter(f => /^skills\/.*\.md$/.test(f))) {
    assert.doesNotMatch(read(file), /\]\([^)]*vl-night-shift/, file);
  }
});

test('the label sync scripts make no retired label (failure: a new repository gets retired labels)', () => {
  for (const script of ['docs/project-tracking/scripts/sync-labels.sh', 'docs/project-tracking/scripts/sync-labels.ps1']) {
    const text = read(script);
    assert.doesNotMatch(text, /night-shift:/, script);
    for (const label of ['needs:plan', 'plan:ready', 'needs:decision', 'needs:operator', 'handoff:pending']) assert.ok(text.includes(label), `${script} ${label}`);
  }
});
