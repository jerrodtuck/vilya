// #379 request 3: one shared standing merge authorization rule in vl-merge-pr.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const mergeSkill = read('skills/vl-merge-pr/SKILL.md');
const section = mergeSkill.split('\n## Standing merge authorization\n')[1]?.split('\n## ')[0] ?? '';
const anchor = 'vl-merge-pr/SKILL.md#standing-merge-authorization';

test('T1a: the section keeps every minimum gate, the class limit and fail closed', () => {
  assert.ok(section, 'section "Standing merge authorization" exists');
  const gates = section.split('5. **Minimum gates.**')[1].split('\n6. ')[0];
  assert.equal(gates.match(/^ {3}\d\. /gm)?.length, 6, 'exactly six minimum gates');
  for (const gate of ['`Closes #<N>`', 'Test command on the PR head', 'crucible signal of `Ready`',
    'no `needs:decision` label', 'mergeable, and no check is red', 'does not change `docs/DECISIONS.md`']) {
    assert.ok(gates.includes(gate), gate);
  }
  for (const rule of ['`none` or an unreadable row means no authorization', 'same repo',
    'from the default branch at merge time', 'merge routing `tests-only` qualifies',
    '`local-smoke` and `live-only` always go to the operator', 'cannot remove',
    'never qualifies', 'Only the orch seat merges', '`sha=` of the tested head',
    'Check both before each merge', '**Fail closed.** If one item fails or you cannot check it, do not merge.']) {
    assert.ok(section.includes(rule), rule);
  }
});

test('T1b: night-shift still never merges and is excluded from the authorization', () => {
  const third = read('skills/vl-night-shift/SKILL.md').split('## 3. Never merge')[1].split('\n## 4.')[0];
  assert.match(third, /\*\*Never merge, never force-push a shared branch, never push to the default branch\.\*\*/);
  assert.ok(third.includes(`(../${anchor}) never\n  applies to night-shift`), 'night-shift exclusion links the rule');
});

test('T1c: every old statement links the one rule instead of calling it unresolved', () => {
  for (const file of ['skills/vl-orch-claude/SKILL.md', 'skills/vl-orch-codex/SKILL.md',
    'skills/vl-orch-cursor/SKILL.md', 'skills/vl-orch-codex/references/board-intake.md']) {
    const text = read(file);
    assert.ok(!text.includes('remains separate and unresolved'), file);
    const link = [...text.matchAll(/\]\(([^)]*vl-merge-pr\/SKILL\.md)#standing-merge-authorization\)/g)][0]?.[1];
    assert.ok(link, `${file} links ${anchor}`);
    assert.equal(path.resolve(root, path.dirname(file), link), path.join(root, 'skills/vl-merge-pr/SKILL.md'), file);
  }
  assert.match(mergeSkill, /nothing merges without the operator's turn\*\*, with one exception: a valid\n> \[standing merge authorization\]\(#standing-merge-authorization\)/);
});

test('T1d: the scenario table keeps each required result', () => {
  const rows = new Map(section.split('\n').filter(l => l.startsWith('| ')).slice(2)
    .map(l => l.split('|').slice(1, 3).map(s => s.trim())));
  assert.equal(rows.size, 7);
  const merge = 'Row and record valid, routing `tests-only`, all gates hold';
  assert.equal(rows.get(merge), 'Orch merges the pinned head and posts the merge note');
  for (const scenario of ['No row, empty value or `none`', 'Row present, record missing or in another repo',
    'Routing `local-smoke`, `live-only` or missing', 'PR changes the row, the record or the merge skill text',
    'A gate fails or cannot be checked', 'Operator revoked']) {
    assert.equal(rows.get(scenario), 'Operator turn', scenario);
  }
});
