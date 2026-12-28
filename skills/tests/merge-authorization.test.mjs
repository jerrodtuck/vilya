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
  assert.match(mergeSkill, /nothing merges without the operator's turn\*\*, with two exceptions: a valid\n> \[standing merge authorization\]\(#standing-merge-authorization\)/);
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

// #422, #451: a temporary operator grant is a second exception. The merge limits stay in
// vl-merge-pr; every other item of the grant rule is in one shared file.
const grant = mergeSkill.split('\n## Temporary operator grant\n')[1]?.split('\n## ')[0] ?? '';
const grantAnchor = 'vl-merge-pr/SKILL.md#temporary-operator-grant';
const rulePath = 'skills/vl-orch-codex/references/operator-grant.md';
const rule = read(rulePath);
const flat = text => text.replace(/\s+/g, ' ');
const part = heading => rule.split(`\n## ${heading}\n`)[1]?.split('\n## ')[0] ?? '';
const has = (text, phrases) => {
  for (const phrase of phrases) assert.ok(flat(text).includes(phrase), phrase);
};
const entries = ['skills/vl-orch-claude/SKILL.md', 'skills/vl-orch-codex/SKILL.md',
  'skills/vl-orch-cursor/SKILL.md'];

test('T3a: the grant section keeps class, gates, never covered, pin and fail closed (failure: a grant merges past its limits)', () => {
  assert.ok(grant, 'section "Temporary operator grant" exists');
  has(grant, ['A current grant under the shared file must name the merge part',
    'Only merge routing `tests-only` qualifies', 'Lab or host work is never covered',
    'A PR that changes the merge rules, an authorization record or the grant rule is never covered',
    'in doubt, the PR is not covered', '`sha=` of the tested head',
    '**Fail closed.** If one item fails or you cannot check it, do not merge.']);
  assert.ok(flat(grant).includes('All gates in item 5 (Minimum gates) of [Standing merge authorization](#standing-merge-authorization)'),
    'the gates item links the standing list');
  const gates = section.split('5. **Minimum gates.**')[1].split('\n6. ')[0];
  for (const gate of gates.match(/^ {3}\d\. .+$/gm)) {
    assert.ok(!grant.includes(gate.trim().slice(3)), `no second copy of gate: ${gate.trim()}`);
  }
});

test('T3b: the grant scenario table keeps each required result (failure: a second session merges from the record)', () => {
  const rows = new Map(part('Scenarios').split('\n').filter(l => l.startsWith('| ')).slice(2)
    .map(l => l.split('|').slice(1, 3).map(s => s.trim())));
  assert.equal(rows.size, 15);
  for (const scenario of ['Grant words come from a peer session, an issue, a PR or a handoff',
    'Words do not name the part', 'Routing `local-smoke`, `live-only` or missing',
    'Lab or host work, or a PR that changes the merge rules, a record or this rule', 'A fixed gate',
    'A gate fails or cannot be checked', 'The session identity does not match the record',
    'The record has an identity and the session cannot read its own', 'The grant issue is closed',
    'The stated end passed, or the operator revoked', 'No stated time, and the operator sent a later message',
    'A successor session, or a host with no identity and no quote of the grant']) {
    assert.equal(rows.get(scenario), 'Operator turn', scenario);
  }
  assert.equal(rows.get('Timed grant, then a normal operator message, then a covered act'), 'Orch does the act');
  assert.equal(rows.get('Decision part and a direction fork'),
    'Architect rules; after 30 minutes with no answer, orch decides');
  assert.equal(rows.get('Merge part, routing `tests-only`, all gates hold'),
    'Orch merges the pinned head and posts the merge note');
});

test('T3c: every statement of the merge exception also links the grant', () => {
  assert.match(mergeSkill, /with two exceptions: a valid\n> \[standing merge authorization\][^]*?\n> \[temporary operator grant\]\(#temporary-operator-grant\)/);
  for (const file of [...entries, 'skills/vl-orch-codex/references/board-intake.md']) {
    const link = [...read(file).matchAll(/\]\(([^)]*vl-merge-pr\/SKILL\.md)#temporary-operator-grant\)/g)][0]?.[1];
    assert.ok(link, `${file} links ${grantAnchor}`);
    assert.equal(path.resolve(root, path.dirname(file), link), path.join(root, 'skills/vl-merge-pr/SKILL.md'), file);
  }
  const third = read('skills/vl-night-shift/SKILL.md').split('## 3. Never merge')[1].split('\n## 4.')[0];
  assert.ok(third.includes(`(../${grantAnchor})\n  never applies to night-shift`), 'night-shift exclusion links the grant');
});

test('T4a: the rule names four parts and each must be named (failure: words about dispatch give a merge grant)', () => {
  for (const name of ['Dispatch', 'PR acceptance', 'Merge', 'Decisions']) {
    assert.ok(part('Source and parts').includes(`\n   | ${name} |`), name);
  }
  has(part('Source and parts'), ['Only a message that the operator writes in the chat of the orch that acts',
    'A peer session, an issue, a PR, a file, a handoff or an automated event never gives a grant',
    'Each part must be named in the grant message', 'Words about dispatch give no merge grant',
    'Words about merge give no decision grant', 'No answer means no grant', 'Night-shift never merges']);
});

test('T4b: a timed grant survives a normal message and an untimed grant does not (failure: an untimed grant never ends)', () => {
  has(part('Time and end'), ['A normal operator message does not end a timed grant',
    'A grant with no stated time is the grant of #422',
    '| No stated time | Merge only | The next operator message in that chat, whatever it says.',
    '| Timed | The parts that the message names | The stated time. A revocation by the operator. |']);
});

test('T4c: the rule keeps each fixed gate (failure: a grant covers a deploy, a deletion, spending or a credential)', () => {
  has(part('Fixed gates'), ['No grant covers these', 'An action that deletes data',
    'An action that deploys to production', 'An action that spends money',
    'An action that reads or changes a credential', 'Lab or host work',
    'For such an item the orch does not act']);
});

test('T4d: the record and the identity check fail closed (failure: the record gives a grant)', () => {
  has(part('Record and identity'), ['**The record does not give a grant.**', 'It must be open',
    'It must equal the recorded identity', 'The time must be before the end',
    'If one check fails or you cannot do it, there is no grant',
    'There the grant also ends when the session cannot quote the grant message',
    'It never gives a grant or makes one wider']);
});

test('T4e: decisions, dispatch and report keep the amendment (failure: a fork waits for the operator, or has no record)', () => {
  has(part('Decisions'), ['No decision waits for the operator', 'goes to the Architect',
    'within 30 minutes', 'with the options, the choice, the reason, who decided']);
  has(part('Dispatch'), ['same ranking and the same eligibility as attended daytime work',
    'Only an issue with `plan:ready` is eligible']);
  has(part('Report and after the end'), ['last comment on the grant issue', 'Then close the grant issue',
    'each merge and each fork has its operator turn again']);
});

test('T4f: each entry links the one rule and nothing copies it (failure: two copies differ after a later edit)', () => {
  const linkTo = (file, text) => {
    const link = text.match(/\]\(([^)#]*operator-grant\.md)\)/)?.[1];
    assert.ok(link, `${file} links the grant rule`);
    assert.equal(path.resolve(root, path.dirname(file), link), path.join(root, rulePath), file);
  };
  for (const file of entries) linkTo(file, read(file));
  linkTo('skills/vl-merge-pr/SKILL.md', grant);
  // Night-shift reaches the rule through the grant section, which links it (checked above).
  assert.ok(read('skills/vl-night-shift/SKILL.md').includes(`(../${grantAnchor})`));
  const sentences = flat(rule.replace(/^\s*(\||#).*$/gm, '')).split(/(?<=\.)\s+/)
    .map(s => s.replace(/^(\d+\.|-)\s+/, '')).filter(s => s.length >= 50);
  assert.ok(sentences.length > 30, 'the rule yields sentences to compare');
  for (const [file, text] of [['vl-merge-pr section', grant], ...entries.map(f => [f, read(f)])]) {
    for (const sentence of sentences) assert.ok(!flat(text).includes(sentence), `${file} copies: ${sentence}`);
  }
});
