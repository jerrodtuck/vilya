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

test('G6: a merge that deploys waits (failure: a merge deploys with no person present)', () => {
  has(merge, ['**Merge deploys to production**', '| `no` |', '| `yes` | Each merge waits for the operator. |',
    '| Blank or absent | Treated as `yes`. |', '`yes — allowed under a grant`',
    'database schema or runs a data migration still waits', 'Only the operator sets the fourth value']);
  assert.match(read('docs/project-tracking/GITHUB-PROJECTS.md'),
    /^\| \*\*Merge deploys to production\*\* \| `yes` \|/m);
});

test('G9: the reply says what the merge part does here (failure: the operator learns from the first waiting PR)', () => {
  has(body, ['merge a PR of any merge routing, inside the merge limits',
    'a PR can merge before the operator looks at it or before its live check',
    'stops each merge. Say that merges wait in this repository']);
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
