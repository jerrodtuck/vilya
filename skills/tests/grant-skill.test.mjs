// #462: the /vl-grant skill and the four gaps of the operator grant rule.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const flat = text => text.replace(/\s+/g, ' ');
const has = (text, phrases) => {
  for (const phrase of phrases) assert.ok(flat(text).includes(phrase), phrase);
};
const skillPath = 'skills/vl-grant/SKILL.md';
const skill = read(skillPath);
const [, frontmatter, body] = skill.match(/^---\n([^]*?)\n---\n([^]*)$/);
const block = frontmatter.match(/^description: \|\n((?: {2}.*\n)+)/m)[1];
const lines = block.trim().split('\n').map(l => l.trim());
const description = lines.join(' ');
const rule = read('skills/vl-orch-codex/references/operator-grant.md');
const merge = read('skills/vl-merge-pr/SKILL.md')
  .split('\n## Temporary operator grant\n')[1].split('\n## ')[0];

test('G1: no model can start the skill (failure: a model starts a grant)', () => {
  assert.match(frontmatter, /^disable-model-invocation: true$/m);
  assert.match(read('skills/vl-grant/agents/openai.yaml'), /^policy:\n {2}allow_implicit_invocation: false$/m);
});

test('G2: the description lists all commands and parts first (failure: the operator does not see the options)', () => {
  const trigger = description.indexOf('Use when');
  assert.ok(trigger > 0, 'has trigger words');
  const first = description.slice(0, trigger);
  const commands = ['/vl-grant (', '/vl-grant for TIME: PARTS (', '/vl-grant until TIME: PARTS (',
    '/vl-grant status (', '/vl-grant revoke (', '/vl-grant revoke PARTS ('];
  for (const command of commands) {
    assert.ok(first.includes(command), command);
    // One command on each line, and each line also ends the item when a menu joins the lines.
    assert.equal(lines.filter(l => l.startsWith(command) && l.endsWith(').')).length, 1, `own line: ${command}`);
  }
  const parts = first.match(/PARTS: ([^.]+)\./)[1];
  for (const part of ['dispatch', 'accept', 'merge', 'decisions', 'all']) {
    assert.match(parts, new RegExp(`\\b${part}\\b`), part);
  }
  assert.ok(description.startsWith('Give the orchestrator a timed grant. Only you can start it. /vl-grant ('),
    'commands come first');
  // A copy of the description must not be a usable grant.
  assert.doesNotMatch(description, /\/vl-grant (for|until) (?!TIME: PARTS )/);
});

test('G3: the skill links the rule and the limits and copies neither (failure: two copies differ after a later edit)', () => {
  const targets = [...body.matchAll(/\]\((\.\.\/[^)#]+)(#[a-z-]+)?\)/g)];
  for (const [, link] of targets) assert.ok(fs.existsSync(path.join(root, 'skills/vl-grant', link)), link);
  assert.ok(targets.some(t => t[1].endsWith('references/operator-grant.md')), 'links the rule');
  assert.ok(targets.some(t => t[2] === '#temporary-operator-grant'), 'links the merge limits');
  const gates = rule.split('\n## Fixed gates\n')[1].split('\n## ')[0].match(/^- .+$/gm);
  assert.ok(gates.length >= 5, 'the rule lists its fixed gates');
  for (const gate of gates) assert.ok(!flat(body).includes(gate.slice(2)), `copies: ${gate}`);
  for (const mergeClass of ['tests-only', 'local-smoke', 'live-only']) {
    assert.ok(!body.includes(mergeClass), `no merge class: ${mergeClass}`);
  }
});

test('G4: no grant on an unverified host or with no time or part (failure: the skill fills a gap itself)', () => {
  has(body, ['This skill does not give a grant', 'Open no issue', 'Never fill in a time or a part',
    'No answer means no grant', '| Codex desktop | No.', '| Cursor | No.',
    'Change no permission mode, no sleep setting and no other setting']);
  // A pasted copy of this file is an operator message: no example in it may be a usable grant.
  const examples = [...body.matchAll(/```text\n([^]*?)```/g)].flatMap(m => m[1].trim().split('\n'));
  assert.equal(examples.length, 3);
  for (const line of examples) assert.ok(line.includes('<parts'), `placeholder parts: ${line}`);
});

test('G5: a typed command has a measured form (failure: a copy of a command gives a grant)', () => {
  has(rule, ['`origin.kind` is `human`', 'no `promptSource`', '`<command-message>vl-grant</command-message>`',
    'An entry of another form is not the typed command']);
  has(rule, ['In a `/vl-grant` command that the operator typed, `all` names the four parts',
    'free-form message, "all", "everything" and "whatever you need" give no part']);
});

const row = (value) => merge.split('\n').map(l => l.trim())
  .find(l => l.startsWith(`| ${value} |`))?.split('|')[2].trim();

test('G6: a tests-only merge goes ahead when it deploys (failure: the merge part does nothing with a blank row)', () => {
  assert.equal(row('`no`'), 'The other limits of this section apply.');
  assert.equal(row('`yes`, blank or absent'), 'Each merge is taken to start a production deploy. '
    + 'A `tests-only` merge goes ahead, inside the other limits of this section. Each other merge waits for the operator.');
  has(merge, ['The earlier value `yes — allowed under a grant` acts as `yes`. It needs no record in `docs/DECISIONS.md`',
    'If item 6 says that the merge starts a production deploy, the note says so']);
  for (const old of ['| `yes` | Each merge waits', 'Treated as `yes`', 'Only the operator sets the fourth value']) {
    assert.ok(!flat(merge).includes(old), `old rule: ${old}`);
  }
  const docRow = read('docs/project-tracking/GITHUB-PROJECTS.md')
    .match(/^\| \*\*Merge deploys to production\*\* \| `yes` \|.+$/m)?.[0];
  assert.ok(docRow?.includes('`yes — never under a grant`, which only the operator sets'), docRow);
});

test('G10: only tests-only deploys (failure: a change with no live check reaches production with no person present)', () => {
  has(merge, ['A `local-smoke` or `live-only` merge that starts a production deploy waits for the operator',
    'So does a merge with a missing routing']);
});

test('G11: never and a migration wait (failure: a schema change or an excluded repository merges unattended)', () => {
  assert.equal(row('`yes — never under a grant`'), 'Each merge waits for the operator.');
  has(merge, ['With a value that is not in this list, each merge waits for the operator',
    '**A migration always waits,** with each value: a PR that changes a database schema or runs a data migration',
    'If you are in doubt, the PR is a migration', 'Only the operator sets `yes — never under a grant`',
    'A seat never removes it']);
});

test('G12: one exception to the deploy gate and a separate report group (failure: another deploy is covered, or the operator cannot find the deploys)', () => {
  has(rule, ['The one exception is the deploy that a covered `tests-only` merge starts',
    'each other deploy stays behind this gate',
    'List the merges that deployed to production first, in their own group',
    'with the merges that deployed in their own group']);
});

test('G13: the desktop dispatch limit is in the rule (failure: work waits and the operator does not know why)', () => {
  const dispatch = rule.split('\n## Dispatch\n')[1].split('\n## ')[0];
  has(dispatch, ['The app refuses to start a session on a turn that an automated event started',
    'start each chip that is ready and does not touch the same files as another',
    'waits as a proposed card', '"ready, not started: the app needs an operator turn"',
    'with any message in the orchestrator chat', 'A normal operator message does not end a timed grant',
    'Do not start the work by another route, for example a worker subagent']);
  has(body, ['ready chips start in this turn, later work waits as a proposed card']);
});

test('G9: the reply says what the merge part does here (failure: the operator learns from the first waiting PR)', () => {
  has(body, ['merge a PR of any merge routing, inside the merge limits',
    'a PR can merge before the operator looks at it or before its live check',
    'say that each merge waits in this repository',
    'say that a covered merge starts a production deploy with no person present']);
});

test('G7: an Architect ruling checks the grant and opens nothing (failure: a ruling opens a gate)', () => {
  has(rule, ['It must be open. Its end must be in the future. It must name the decision part',
    'the fork goes to the operator as normal', 'clears no fixed gate and no merge limit', '"ruled under grant"']);
  assert.match(read('skills/vl-arch/SKILL.md'), /operator-grant\.md#decisions\) says/);
});

test('G8: the catalog has vl-grant', () => {
  assert.ok(read('docs/design/codex-skill-coverage.md').includes('| [vl-grant](../../skills/vl-grant/SKILL.md) |'));
  assert.ok(read('README.md').includes('`/vl-grant`'));
});
