import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const RULE = 'vl-handoff/references/local-files.md';

// Each entry through which a session writes local files. An entry without the
// link starts a session that never reads the rule (#435).
const entries = [
  'skills/vl-chip/SKILL.md', 'skills/vl-start-feature/SKILL.md',
  'skills/vl-cursor-handoff/SKILL.md', 'skills/vl-lab/SKILL.md', 'skills/vl-orch-claude/SKILL.md',
  'skills/vl-orch-codex/SKILL.md', 'skills/vl-orch-cursor/SKILL.md', 'skills/vl-arch/SKILL.md',
  'skills/vl-plan/references/planner-contract.md',
];

test('each entry links the local files rule, and both vl-chip brief sections name the local/ path', () => {
  assert.ok(fs.existsSync(path.join(root, 'skills', RULE)));
  for (const entry of entries) {
    const link = path.posix.relative(path.posix.dirname(entry), 'skills/' + RULE);
    assert.ok(read(entry).includes('](' + link + ')'), entry + ' does not link ' + link);
  }
  const chip = read('skills/vl-chip/SKILL.md');
  const briefs = {
    codex: chip.split('### Codex self-contained worker brief')[1].split('After interruption')[0],
    claude: chip.split('## 2. The self-contained brief')[1].split('## 2a.')[0],
  };
  for (const [name, body] of Object.entries(briefs)) {
    assert.ok(body.includes('absolute path of `local/` of the main clone'), name + ' brief path item');
    assert.ok(body.includes('](../' + RULE + ')'), name + ' brief rule link');
  }
});

const slug = h => h.toLowerCase().replace(/[^a-z0-9 -]/g, '').trim().replaceAll(' ', '-');
const section = (text, heading) => text.split('\n## ' + heading + '\n')[1]?.split('\n## ')[0] ?? '';
const CASE = 'A Claude Code worker in an isolated worktree';

// Prevents: an edit drops the case or its limits, so a Claude Code worker tries the
// refused write again, or the text claims hosts that nobody tested (#449).
test('the rule keeps the Claude Code worktree case and its limits', () => {
  const body = section(read('skills/' + RULE), CASE);
  for (const fact of [
    'The worker does not write to `local/` of the main clone.',
    'short-lived files in the host scratch folder and deletes them',
    'results on the owning issue',
    'gives the scratch path',
    'saves that evidence in `local/evidence/<issue>/` at acceptance',
    'A seat in the main clone writes to `local/` as before.',
    'The Edit tool, Codex and Cursor were not tested.',
  ]) assert.ok(body.includes(fact), fact);
});

// Prevents: the unconditional stop returns and halts a worker that has no defect,
// or the exception grows into a shell write around the host (#449).
test('a refused write stays a stop except the known case, with no shell write around it', () => {
  const stops = section(read('skills/' + RULE), 'Stops');
  assert.ok(stops.includes('One known case is not a stop: [a Claude Code worker in an isolated worktree](#' + slug(CASE) + ')'));
  assert.ok(stops.includes('In each other case, if a host refuses a write to `local/`, stop'));
  assert.ok(stops.includes('Never use a shell write to go around a refused Write tool call.'));
  const refusals = stops.split('\n').filter(line => line.includes('refuses a write'));
  assert.ok(refusals.every(line => line.startsWith('- In each other case')), 'unconditional stop');
});

// Prevents: a brief or the close-out sends a Claude Code worktree worker to local/.
test('both vl-chip briefs and the close-out point to the Claude Code case', () => {
  const link = '](../' + RULE + '#' + slug(CASE) + ')';
  assert.equal(read('skills/vl-chip/SKILL.md').split(link).length - 1, 2, 'vl-chip briefs');
  assert.ok(read('skills/vl-finish-feature/SKILL.md').includes(link), 'vl-finish-feature');
});

// Prevents: the general host-scratch exemption returns in a later edit, or a session
// loses the one folder for its drafts (#435).
test('the rule puts scratch files in local/scratch/ with no general host-scratch exemption', () => {
  const rule = read('skills/' + RULE);
  assert.ok(section(rule, 'The subfolders').includes('\n| `local/scratch/<session or issue>/` |'), 'scratch row');
  assert.ok(!rule.includes('## The scratch folder of the host'), 'host scratch section');
  const unmoved = section(rule, 'What this rule does not move').split('\n').filter(line => line.startsWith('- '));
  assert.equal(unmoved.length, 3, unmoved.join('\n'));
  assert.ok(unmoved.every(line => !/scratch/i.test(line)), 'host scratch exemption');
  assert.ok(section(rule, 'Protection of `local/`').includes('- `local/scratch/` of its own session or issue.'), 'deletion');
});

// Adoption (#438): the rule and vl-start-feature send a seat to the procedure,
// and the procedure keeps the two gates that protect old files.
test('the rule and vl-start-feature link the adoption procedure, which keeps its gates', () => {
  const rule = read('skills/' + RULE);
  const start = read('skills/vl-start-feature/SKILL.md');
  const adoption = read('skills/vl-handoff/references/local-files-adoption.md');
  assert.ok(rule.includes('](local-files-adoption.md)'), 'rule link');
  assert.ok(start.includes('](../vl-handoff/references/local-files-adoption.md)'), 'vl-start-feature link');
  assert.ok(start.includes('offer the operator the old-file list'), 'vl-start-feature offer');
  for (const gate of [
    "Nothing is moved or deleted without the operator's yes for that list.",
    'A file that a running program uses moves only in a planned stop.',
    '](local-files.md#what-this-rule-does-not-move)',
  ]) assert.ok(adoption.includes(gate), gate);
  // Each link from the procedure to a rule heading names a heading that the rule has.
  const headings = new Set([...rule.matchAll(/^## (.+)$/gm)].map(m => slug(m[1])));
  const anchors = [...adoption.matchAll(/\]\(local-files\.md#([^)]+)\)/g)].map(m => m[1]);
  assert.ok(anchors.length >= 4);
  for (const anchor of anchors) assert.ok(headings.has(anchor), 'no rule heading for #' + anchor);
});
