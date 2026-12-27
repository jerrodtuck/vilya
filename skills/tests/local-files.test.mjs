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
  'skills/vl-chip/SKILL.md', 'skills/vl-start-feature/SKILL.md', 'skills/vl-night-shift/SKILL.md',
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
  const slug = h => h.toLowerCase().replace(/[^a-z0-9 -]/g, '').trim().replaceAll(' ', '-');
  const headings = new Set([...rule.matchAll(/^## (.+)$/gm)].map(m => slug(m[1])));
  const anchors = [...adoption.matchAll(/\]\(local-files\.md#([^)]+)\)/g)].map(m => m[1]);
  assert.ok(anchors.length >= 4);
  for (const anchor of anchors) assert.ok(headings.has(anchor), 'no rule heading for #' + anchor);
});
