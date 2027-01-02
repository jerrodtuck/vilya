// #484: intake, labels, markers and board Status have one rule each, in one place.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const CANON = 'docs/project-tracking/GITHUB-PROJECTS.md';
const INTAKE = 'skills/vl-orch-codex/references/board-intake.md';
const skillFiles = fs.readdirSync(path.join(root, 'skills'), { recursive: true })
  .map(f => `skills/${f.replaceAll('\\', '/')}`)
  .filter(f => !f.startsWith('skills/tests/') && fs.statSync(path.join(root, f)).isFile());

const section = (text, heading) => text.split(`\n## ${heading}\n`)[1]?.split('\n## ')[0] ?? '';
const markerName = text => /^(vilya-[a-z0-9-]+(?::v\d+)?)/.exec(text)?.[1];
const table = section(read(INTAKE), 'Marker table').split('\n')
  .map(line => /^\| `([^`]+)`/.exec(line)?.[1]).filter(Boolean);

test('each marker that a skill or the canon writes is in the marker table (failure: a marker with no definition)', () => {
  const known = new Set(table.map(markerName));
  assert.ok(known.size >= 7, 'the marker table is not found');
  const unknown = [...skillFiles, CANON].flatMap(file => [...read(file).matchAll(/<!--\s*(vilya-[^\s>]*)/g)]
    .filter(match => !known.has(markerName(match[1])))
    .map(match => `${file}: ${match[1]}`));
  assert.deepEqual(unknown, []);
});

test('the canon states no poller cadence and no seeding rule (failure: two cadences for one poller)', () => {
  const canon = read(CANON);
  assert.doesNotMatch(canon, /[≥>]=?\s*\d+\s*s\b|\b\d+[ -]seconds?\b|\bcadence \*\*/i);
  assert.doesNotMatch(canon, /re-seed|last-seen/i);
  assert.ok(canon.includes('references/board-intake.md#schedule-and-silent-checks'));
});

test('no skill cites a procedure or a seat that does not exist (failure: a reader cannot follow the pointer)', () => {
  for (const file of skillFiles) {
    const flat = read(file).replace(/\s+/g, ' ');
    assert.doesNotMatch(flat, /blocked-state procedure|§ Standing loop|Codex orch planning ownership/i, file);
  }
});
