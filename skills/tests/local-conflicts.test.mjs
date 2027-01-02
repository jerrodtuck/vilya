// #485: local files, worktrees, processes and the runner check have one rule each.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const markdown = fs.readdirSync(path.join(root, 'skills'), { recursive: true })
  .map(file => `skills/${file.replaceAll('\\', '/')}`).filter(file => file.endsWith('.md'));

// Each permitted line that names the user profile. The Cursor worktree folder is the one
// permitted place. The other lines say how to write a path as text, or name a file to read.
const permitted = [
  /\.cursor[\\/]worktrees/,
  /Write a path in the user profile with `%USERPROFILE%`/,
  /session transcript: the `\.jsonl` file under `~\/\.claude\/projects\/`/,
];

test('no skill sends a file or a checkout to the user profile or next to the repository', () => {
  const found = [];
  for (const file of markdown) {
    let fenced = false;
    read(file).split('\n').forEach((line, index) => {
      if (/^\s*```/.test(line)) fenced = !fenced;
      const profile = /%USERPROFILE%|\$HOME\b|\$env:USERPROFILE|(^|[\s`"'])~[\\/]/.test(line)
        && !permitted.some(one => one.test(line));
      const parent = fenced ? /(^|[\s"'])\.\.[\\/]/.test(line) : /`(git worktree add )?\.\.[\\/]pr-|git worktree add \.\./.test(line);
      if (profile || parent) found.push(`${file}:${index + 1}: ${line.trim()}`);
    });
  }
  assert.deepEqual(found, []);
});

test('the three files have the same two process sentences, and none permits an exception', () => {
  const sentences = 'A chip stops only a process that it started. A chip never stops, kills or restarts a shared host, and a brief can name no exception.';
  for (const slug of ['vl-chip', 'vl-orch-cursor', 'vl-orch-claude']) {
    const flat = read(`skills/${slug}/SKILL.md`).replace(/\s+/g, ' ');
    assert.ok(flat.includes(sentences), `${slug}: the two sentences`);
    assert.doesNotMatch(flat, /may stop\/restart/, slug);
  }
});

// #494: a session in the main clone starts a lab run. Other live checks stay chips.
const liveChecks = slug => {
  const text = read(`skills/${slug}/SKILL.md`);
  const section = text.split('\n## Live checks are chips; a lab run is not\n')[1] ?? '';
  return section.split('\n\n').slice(0, 2).map(one => one.replace(/\s+/g, ' ').trim());
};

test('no orchestrator skill or vl-chip sends a run on the shared lab VM to a chip or a worker', () => {
  for (const file of markdown) assert.doesNotMatch(read(file).replace(/\s+/g, ' '), /lab rollout steps|Lab runs are chips/i, file);
  const rules = {
    'vl-orch-claude': 'A run on the shared lab VM is not a chip.',
    'vl-orch-cursor': 'A run on the shared lab VM is not a chip.',
    'vl-orch-codex': 'A separate session in the main clone, which the operator opens, starts each run on the shared lab VM. A worker and this orchestrator do not start it.',
    'vl-chip': 'A worker does not start a run on the shared lab VM. It states the necessary run and the evidence on the issue.',
  };
  for (const [slug, rule] of Object.entries(rules)) {
    assert.ok(read(`skills/${slug}/SKILL.md`).replace(/\s+/g, ' ').includes(rule), slug);
  }
  for (const slug of ['vl-orch-claude', 'vl-orch-cursor']) {
    assert.ok(liveChecks(slug)[1]?.includes('A separate session in the main clone, which the operator opens, starts the run. The orchestrator does not start it.'), slug);
  }
});

test('vl-orch-claude and vl-orch-cursor have the same live check paragraphs, other than brief and kickoff', () => {
  const claude = liveChecks('vl-orch-claude');
  assert.equal(claude.length, 2);
  assert.deepEqual(liveChecks('vl-orch-cursor'), claude.map(one => one.replace('the brief states', 'the kickoff states')));
});

test('end-to-end smokes and probe runs are still chips', () => {
  for (const slug of ['vl-orch-claude', 'vl-orch-cursor']) {
    assert.ok(liveChecks(slug)[0]?.startsWith('Live verification other than a lab run (end-to-end smokes, probe runs) is dispatched as a chip'), slug);
  }
});

test('the Cursor kickoff list has the local files line and the CI runner line of vl-chip', () => {
  const brief = read('skills/vl-chip/SKILL.md').split('## 2. The self-contained brief')[1].split('## 2a.')[0];
  const kickoff = read('skills/vl-orch-cursor/SKILL.md').split('4. **Leave a self-contained kickoff**')[1].split('\n5. ')[0];
  for (const start of ['- **Local files (#435)**', '- **CI workflows (#450)**']) {
    const line = brief.split('\n').find(one => one.startsWith(start));
    assert.ok(line && kickoff.includes(line), start);
  }
});

test('each changelog.d path in vl-update-docs has its folder', () => {
  const text = read('skills/vl-update-docs/SKILL.md');
  assert.ok(text.includes('docs/project-tracking/changelog.d/'));
  assert.doesNotMatch(text, /(?<!docs\/project-tracking\/)changelog\.d/);
});

// Without this row, the remote-branch test would pass for `pr-<n>` while PR <n> is open.
test('vl-prune has a row for pr-<n> and decides it by the state of the PR', () => {
  const prune = read('skills/vl-prune/SKILL.md');
  assert.match(prune, /\n\| PR check \(`\/vl-merge-pr`\) \|[^\n]*`pr-<n>`/);
  assert.ok(prune.includes('**PR check rows:** gates 4 and 5 are one gate.'));
  assert.ok(prune.includes('gh api repos/<owner>/<repo>/pulls/<n> --jq .state'));
  assert.ok(prune.includes('`not removed: unknown name`'));
});

test('the runner rule says that only standard hosted runners are free for a public repository', () => {
  const rule = read('skills/vl-handoff/references/ci-runners.md');
  assert.ok(rule.includes('| Public | Standard GitHub-hosted | Free |'));
  assert.ok(rule.includes('Larger runners are billed also for a public repository.'));
  assert.ok(read('docs/project-tracking/GITHUB-PROJECTS.md').includes('Standard GitHub-hosted runners are free for a public repository'));
});

// #492: a person can commit on a `pr-<n>` branch, and `git branch -D` would delete that commit.
test('vl-prune compares the commits of pr-<n> with the PR head and skips the row on an error', () => {
  const prune = read('skills/vl-prune/SKILL.md');
  assert.ok(prune.includes('git fetch origin "pull/<n>/head" && git rev-list "pr-<n>" --not FETCH_HEAD'));
  assert.match(prune, /\n\| Exit 0 and one or more commit IDs \| `skip: local commits`\. Print each commit/);
  assert.match(prune, /\n\| The fetch fails, or a command gives an error \| `skip: not checked`\. Prune skips the row\. \|/);
});

test('a worker in an isolated worktree starts no lab run, in the lab README and in the local files rule', () => {
  assert.ok(read('skills/vl-lab/resources/test-vm/README.md')
    .includes('If you are a worker in an isolated worktree, do not start a run; ask on the issue.'));
  assert.ok(read('skills/vl-handoff/references/local-files.md').split('## A Claude Code worker in an isolated worktree')[1]
    .split('\n## ')[0].includes('The worker starts no lab run.'));
});
