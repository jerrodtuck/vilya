// #482: an older "never" or "only" sentence must not hide the operator grant.
// Kind A: the operator's turn is the only way. The paragraph links the grant rule.
// No exception: a role never does the act, or the sentence is already limited.
// A paragraph here is also one list item or one table row.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const rule = path.join(root, 'skills/vl-orch-codex/references/operator-grant.md');
const canon = 'docs/project-tracking/GITHUB-PROJECTS.md';

const kindA = [
  "A merge is the operator's turn",
  'Unattended work has',
  'elapsed time is not approval',
  "implement until the operator's pick",
  'on the issue or relays it here',
  'product-direction forks remain operator decisions',
  'operator decides product-direction forks',
  'only via orchestrator dispatch',
  'hard stop for operator choice',
  'before any chip is dispatched',
  'without giving the operator options',
  'on the issue, and wait for the operator',
  'without an operator call',
  'waits for the operator pick (issue',
  'stop dependent work until the operator decides',
  'operator pick gate',
  'the operator still decides',
  'The operator decides real unresolved tradeoffs',
  'real forks need operator choice',
  'design fork stops for operator choice',
];

const noException = [
  // A role never does the act. A grant gives nothing to a worker or to the Planner.
  'A worker never merges',
  'Worker never dispatches nested sessions',
  'never merges.',
  'never merge; never push to the default branch',
  'Chips never self-merge',
  'Never merge. Never push the default branch',
  'Planner and workers never merge under it',
  'Workers never merge',
  'The Planner never dispatches or implements',
  'Never dispatch, implement or merge',
  'never dispatch, never write to the board',
  'Chips never merge, never spawn sessions',
  // The sentence already names its exceptions, or a mode with no grant.
  "nothing merges without the operator's turn",
  "Do not implement until the operator records the pick on the issue, or relays it attended",
  // The merge limits, and rules that a grant does not change.
  'with operator merge authorization; architect, router',
  'that the operator recorded in advance',
  'holds only its merge limits',
  'Do not merge until the body is fixed',
  'Confirm with the operator that smoke already happened',
  'until the operator caught it',
  'opens that gate for a',
  'that starts a production deploy waits for the operator',
  'which only the operator sets',
  'within operator merge authorization',
  'or operator merge authority',
  'changes ownership or operator merge authority',
  'declared operator confirmation before merge',
  // No merge, dispatch or pick of work.
  'do not nag the operator',
  'are an operator UI choice',
];

const exception = /Exception: a current operator grant/;
const plain = s => s.replaceAll('**', '').replace(/\]\([^)]*\)/g, ']').replace(/[[\]]/g, '');
const files = [canon, ...fs.readdirSync(path.join(root, 'skills'), { recursive: true })
  .map(f => `skills/${f.replaceAll('\\', '/')}`)
  // The writing examples are sample reports, not rules.
  .filter(f => f.endsWith('.md') && !f.endsWith('-examples.md'))];
const blocks = files.flatMap(file => fs.readFileSync(path.join(root, file), 'utf8')
  .replaceAll('\r\n', '\n')
  .split(/\n\s*\n|\n(?=\s*(?:[-*] |\d+\. |\||#))/)
  .map(raw => ({ file, raw, text: plain(raw.replace(/\n\s*>?\s*/g, ' ')) })));

const linksRule = ({ file, raw }) => [...raw.matchAll(/\]\(([^)#]*operator-grant\.md)(?:#[^)]*)?\)/g)]
  .some(([, link]) => path.resolve(root, path.dirname(file), link) === rule);

test('each kind A sentence links the grant rule in its paragraph', () => {
  for (const phrase of kindA) {
    const found = blocks.filter(b => b.text.includes(phrase));
    assert.ok(found.length, `stale list entry: ${phrase}`);
    for (const block of found) assert.ok(linksRule(block), `${block.file}: no grant rule link: ${phrase}`);
  }
});

test('a sentence that gets no exception has none in its paragraph', () => {
  for (const phrase of noException) {
    const found = blocks.filter(b => b.text.includes(phrase));
    assert.ok(found.length, `stale list entry: ${phrase}`);
    for (const block of found) assert.doesNotMatch(block.text, exception, `${block.file}: ${phrase}`);
  }
});

test('each operator-only sentence about a merge, a dispatch or a pick is classified', () => {
  for (const { file, text } of blocks) {
    for (const sentence of text.split(/(?<=[.!?])\s+(?=[A-Z*`])|\s*\|\s*/)) {
      const words = sentence.replace(/(tests|live)-only/g, '');
      if (!/operator/i.test(words) || !/\b(only|never|until)\b/i.test(words)
        || !/\b(merg|dispatch|pick)/i.test(words)) continue;
      assert.ok([...kindA, ...noException].some(p => sentence.includes(p)),
        `classify this sentence (${file}): ${sentence}`);
    }
  }
});

test('vl-finish-feature gives a worker no way to merge', () => {
  const skill = fs.readFileSync(path.join(root, 'skills/vl-finish-feature/SKILL.md'), 'utf8');
  assert.doesNotMatch(skill, /unless the operator asks/);
  assert.match(skill, /A worker never merges\./);
});
