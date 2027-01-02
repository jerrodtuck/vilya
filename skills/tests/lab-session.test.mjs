// #496: a lab session reads one file that says how to work, and the orchestrator's ask gives the operator one paste text.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const flat = text => text.replace(/\s+/g, ' ');
const rulePath = 'skills/vl-lab/references/lab-session.md';
const rule = () => flat(read(rulePath));
const section = (text, heading) => text.split(`\n## ${heading}\n`)[1]?.split('\n## ')[0] ?? '';
const holds = (...sentences) => {
  const text = rule();
  for (const sentence of sentences) assert.ok(text.includes(sentence), sentence);
};

test('vl-lab links the lab session rule', () => {
  assert.ok(fs.existsSync(path.join(root, rulePath)));
  assert.ok(flat(read('skills/vl-lab/SKILL.md'))
    .includes('In a lab session, read the [lab session rule](references/lab-session.md) first and follow it.'));
});

test('a lab session works in the main clone', () => {
  holds('Work in the main clone of the repository, on the computer that has the lab. If you are in a worktree, stop and say so.');
});

test('a lab session runs only when the main clone is on the default branch', () => {
  holds('The branch must be the default branch. If it is not, stop and report on the owning issue. Do not change it:');
});

test('a lab session puts its run files in local/lab/<run>/ of the main clone', () => {
  holds('Put the run files in `local/lab/<run>/` of the main clone, also for a run for an open PR.');
});

test('a lab session commits nothing and changes no tracked file', () => {
  holds(
    'Run no git command that changes the clone: no checkout, switch, pull, merge, rebase, reset, stash, commit or push. Change no tracked file.',
    'The only git changes that you make are the fetch and the new worktree',
  );
});

test('a lab session posts its result on the owning issue', () => {
  holds('Post one comment on the owning issue. Start it with `<!-- vilya-handoff:v1 mode=record-only -->`.');
});

test('a run for an open PR uses the checkout pr-<n> at the head SHA of the ask', () => {
  holds(
    'Make the PR check checkout `pr-<n>` in the worktree folder of your host, as [vl-merge-pr section 2](../../vl-merge-pr/SKILL.md#2-smoke--checkout-when-owed) says.',
    'If it is not the SHA of the ask, stop and report on the owning issue.',
    'If a command that makes the checkout fails, stop and report on the owning issue.',
    'Verify that the checkout is at the SHA of the ask',
    'git -C "<folder>" rev-parse HEAD',
    'Do not remove the checkout.',
    'If the ask names no PR and the run needs code that is not on the default branch, stop and report on the owning issue.',
  );
  assert.ok(read('skills/vl-merge-pr/SKILL.md').includes('\n## 2. Smoke + checkout (when owed)\n'), 'link target');
});

test('the paste text starts the skill and names the issue, the run, the evidence and the PR', () => {
  const text = section(read(rulePath), 'The paste text of the ask').split('```text\n')[1]?.split('\n```')[0] ?? '';
  const lines = text.split('\n');
  assert.equal(lines[0], '/vl-lab');
  for (const line of [
    'Lab session for <owner/repo>, issue #<N>.',
    'Run: <the run that is necessary>',
    'Evidence: <the evidence to collect>',
    'PR: <PR number and full head SHA, or none>',
    'Network: <the lab hosts that the run reaches and the data that it changes there, or none>',
    'Ask: <link to the operator ask comment>',
    'Read references/lab-session.md of the vl-lab skill first and follow it.',
  ]) assert.ok(lines.includes(line), line);
  holds('On Codex the first line is `$vl-lab`.');
});

// #436: the operator approves each networked run by starting the lab session.
test('a run is networked only when the Network line of the ask is not none', () => {
  holds(
    'With a `Network:` line that is not `none`, the run is networked. The operator approved it by starting this session.',
    'Pass the link of the ask as the network request',
    'With `none`, or with no such line, do not ask the engine for a network.',
  );
});

// #498: a product repository has the rule only in its installed vl-lab skill.
test('the rule names no path that exists only in Vilya', () => {
  assert.ok(!read(rulePath).includes('skills/vl-lab/'));
});

// #498: a repository that does not ignore the worktree folder shows it as untracked after a PR run.
test('the end check expects the worktree folder of the PR checkout', () => {
  const end = flat(section(read(rulePath), 'The end'));
  assert.ok(end.includes('They must be the same as at the start, with one exception: after a run for an open PR, a new `??` line for the worktree folder of the checkout, or for a folder that contains it, is expected. An example is `?? .claude/`. It is not a difference. Say in the result that the status is the same, or say what is different.'));
});

test('each orchestrator skill links the lab session rule where it gives the lab rule', () => {
  const sections = {
    'vl-orch-claude': 'Live checks are chips; a lab run is not',
    'vl-orch-cursor': 'Live checks are chips; a lab run is not',
    'vl-orch-codex': 'Plan, then dispatch',
  };
  for (const [slug, heading] of Object.entries(sections)) {
    assert.ok(flat(section(read(`skills/${slug}/SKILL.md`), heading))
      .includes('paste text of the [lab session rule](../vl-lab/references/lab-session.md), filled in.'), slug);
  }
});
