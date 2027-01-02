import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, writeFileSync, renameSync, unlinkSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const cli = fileURLToPath(new URL('./select-checks.mjs', import.meta.url));
function history(t, files) {
  const cwd = mkdtempSync(join(tmpdir(), 'vilya-impact-'));
  // Only this test-owned, freshly created directory is removed.
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  const git = (...args) => execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
  const write = (file, body = 'fixture\n') => {
    mkdirSync(dirname(join(cwd, file)), { recursive: true });
    writeFileSync(join(cwd, file), body);
  };
  const commit = () => {
    git('add', '.');
    git('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', 'fixture');
    return git('rev-parse', 'HEAD');
  };
  git('init', '-q');
  write('seed');
  for (const file of files) write(file);
  const base = commit();
  return { cwd, git, write, commit, base, run: (head, mode = 'pull_request', from = base, facts = '') =>
    spawnSync(process.execPath, [cli, from, head, mode], { cwd, encoding: 'utf8', env: { ...process.env, GITHUB_OUTPUT: '', GITHUB_STEP_SUMMARY: '', PR_RUN_FACTS: facts } }) };
}
function selection(fixture, head, ...args) {
  const result = fixture.run(head, ...args);
  assert.equal(result.status, 0, result.stderr);
  const { lint, registry, skills, tooling } = JSON.parse(result.stdout);
  return { lint, registry, skills, tooling };
}
const all = { lint: true, registry: true, skills: true, tooling: true };

test('real CLI distinguishes docs from shared delivery and broadens dependencies/unknown impact', t => {
  const f = history(t, []);
  f.write('docs/project-tracking/changelog.d/example.md');
  assert.deepEqual(selection(f, f.commit()), { lint: false, registry: false, skills: false, tooling: false });
  f.write('skills/vl-plan/references/planner-contract.md');
  assert.deepEqual(selection(f, f.commit()), { lint: false, registry: true, skills: true, tooling: false });
  f.write('apps/skill-registry/package-lock.json');
  assert.deepEqual(selection(f, f.commit()), { lint: true, registry: true, skills: true, tooling: false });
  f.write('scripts/new-loader.mjs');
  assert.deepEqual(selection(f, f.commit()), all);
  f.write('scripts/evaluation/owner-campaign.mjs');
  const campaign = JSON.parse(f.run(f.commit()).stdout);
  assert.match(campaign.unverified[0], /Owner-specific campaign verification required/);
});

test('missing/malformed base fails visibly; default-branch mode selects full regression', t => {
  const f = history(t, []);
  for (const base of ['', 'not-a-sha', 'f'.repeat(40)]) {
    const result = f.run(f.base, 'pull_request', base);
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /Selection failed visibly/);
    assert.equal(result.stdout, '');
  }
  assert.deepEqual(selection(f, f.base, 'push'), all);
});

test('rename out of shared delivery keeps old-path consumers; deletion keeps registry checks', t => {
  const shared = 'skills/example/SKILL.md';
  const registry = 'apps/skill-registry/src/removed.ts';
  const f = history(t, [shared, registry]);
  mkdirSync(join(f.cwd, 'docs'), { recursive: true });
  renameSync(join(f.cwd, shared), join(f.cwd, 'docs', 'moved.md'));
  unlinkSync(join(f.cwd, registry));
  const head = f.commit();
  assert.deepEqual(selection(f, head), { lint: true, registry: true, skills: true, tooling: false });
  const result = JSON.parse(f.run(head).stdout);
  assert.ok(result.paths.includes(shared));
  assert.ok(result.paths.includes('docs/moved.md'));
  assert.ok(result.paths.includes(registry));
});

test('R8 (#430) a change to docs/lab/RUNBOOK.md selects the registry and skills checks; other lab docs stay docs-only', t => {
  const f = history(t, []);
  f.write('docs/lab/RUNBOOK.md');
  const runbook = f.commit();
  assert.deepEqual(selection(f, runbook), { lint: false, registry: true, skills: true, tooling: false });
  f.write('docs/lab/notes.md');
  assert.deepEqual(selection(f, f.commit(), 'pull_request', runbook), { lint: false, registry: false, skills: false, tooling: false });
});

test('#506 a default-branch push runs nothing only when a successful PR run tested the same tree', t => {
  const f = history(t, []);
  const main = f.git('rev-parse', '--abbrev-ref', 'HEAD');
  f.git('checkout', '-qb', 'feature');
  f.write('apps/skill-registry/src/feature.ts');
  const prHead = f.commit();
  f.git('checkout', '-q', main);
  // A squash merge makes a new commit with the content of the PR head.
  f.git('merge', '-q', '--squash', 'feature');
  const merged = f.commit();

  const pr = { number: 7, merged_at: '2027-01-02T00:00:00Z', merge_commit_sha: merged, head: { sha: prHead }, base: { ref: 'master' } };
  const run = { head_sha: prHead, event: 'pull_request', run_number: 1, status: 'completed', conclusion: 'success', html_url: 'https://example.invalid/runs/1' };
  const file = join(f.cwd, '.git', 'facts.json');
  const push = (head, facts) => {
    writeFileSync(file, typeof facts === 'string' ? facts : JSON.stringify(facts));
    const result = f.run(head, 'push', f.base, file);
    assert.equal(result.status, 0, result.stderr);
    const { lint, registry, skills, tooling, reasons } = JSON.parse(result.stdout);
    return { selected: { lint, registry, skills, tooling }, reason: reasons.join(' ') };
  };
  const none = { lint: false, registry: false, skills: false, tooling: false };

  const same = push(merged, { pulls: [pr], runs: [run] });
  assert.deepEqual(same.selected, none);
  assert.match(same.reason, /same content as the PR run: #7 https:\/\/example\.invalid\/runs\/1/);

  const doubts = {
    'no PR': [{ pulls: [], runs: [] }, /names 0 pull requests/],
    'two PRs': [{ pulls: [pr, { ...pr, number: 8 }], runs: [run] }, /names 2 pull requests/],
    'unmerged PR': [{ pulls: [{ ...pr, merged_at: null }], runs: [run] }, /not the merged pull request/],
    'other merge commit': [{ pulls: [{ ...pr, merge_commit_sha: f.base }], runs: [run] }, /not the merged pull request/],
    'other base branch': [{ pulls: [{ ...pr, base: { ref: 'codex/x' } }], runs: [run] }, /not the merged pull request/],
    'no run': [{ pulls: [pr], runs: [] }, /did not end with success/],
    'failed run': [{ pulls: [pr], runs: [{ ...run, conclusion: 'failure' }] }, /did not end with success/],
    'unfinished rerun': [{ pulls: [pr], runs: [run, { ...run, run_number: 2, status: 'in_progress', conclusion: null }] }, /did not end with success/],
    'head commit not fetched': [{ pulls: [{ ...pr, head: { sha: 'f'.repeat(40) } }], runs: [run] }, /lookup failed/],
    'broken facts': ['{', /lookup failed/],
  };
  for (const [name, [facts, reason]] of Object.entries(doubts)) {
    const result = push(merged, facts);
    assert.deepEqual(result.selected, all, name);
    assert.match(result.reason, reason, name);
  }

  // The base moved after the PR run, so the merged content was never tested.
  f.write('apps/skill-registry/src/other.ts');
  const moved = f.commit();
  const different = push(moved, { pulls: [{ ...pr, merge_commit_sha: moved }], runs: [run] });
  assert.deepEqual(different.selected, all);
  assert.match(different.reason, /content differs from the head of #7/);

  const noFile = f.run(merged, 'push', f.base, join(f.cwd, '.git', 'absent.json'));
  assert.deepEqual(JSON.parse(noFile.stdout).skills, true);
});
