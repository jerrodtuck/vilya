import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { format, report, runners } from '../vl-finish-feature/scripts/ci-runners.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const script = path.join(root, 'skills/vl-finish-feature/scripts/ci-runners.mjs');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const git = (cwd, ...args) => execFileSync('git', ['-C', cwd, ...args], { encoding: 'utf8' });
const write = (file, text) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, text); };
const RULE = 'vl-handoff/references/ci-runners.md';

const job = runsOn => `on: push\njobs:\n  build:\n    ${runsOn}\n    steps:\n      - run: echo\n`;
const kinds = text => runners(text).map(entry => entry.kind);

// Prevents: a worker session starts and never reads the rule.
test('each worker entry links the runner rule, and both vl-chip brief sections name it', () => {
  for (const name of ['vl-start-feature', 'vl-chip', 'vl-cursor-handoff', 'vl-finish-feature']) {
    assert.ok(read(`skills/${name}/SKILL.md`).includes(`](../${RULE})`), name);
  }
  const chip = read('skills/vl-chip/SKILL.md');
  const briefs = {
    codex: chip.split('### Codex self-contained worker brief')[1].split('After interruption')[0],
    claude: chip.split('## 2. The self-contained brief')[1].split('## 2a.')[0],
  };
  for (const [name, body] of Object.entries(briefs)) assert.ok(body.includes(`](../${RULE})`), name + ' brief');
  assert.ok(read('docs/project-tracking/GITHUB-PROJECTS.md').includes(`](../../skills/${RULE})`), 'canon pointer');
});

// Prevents: a later edit loses the default, the exception or a limit.
test('the rule keeps the default, the exception and the three limits', () => {
  const rule = read('skills/' + RULE);
  for (const fact of [
    'A job in a private repository runs on a self-hosted runner of the operator by default.',
    "A GitHub-hosted runner needs the operator's yes for that workflow.",
    '**A public repository keeps hosted runners.**',
    '**A Linux job needs a Linux runner.**',
    '**A self-hosted runner is not clean.**',
    'The job waits. Do not change to a hosted runner automatically.',
    'do not guess the labels',
    'A repository with unknown visibility is not public.',
  ]) assert.ok(rule.includes(fact), fact);
});

// Prevents: the check hides a hosted runner.
test('classifies each literal form of runs-on', () => {
  for (const [runsOn, kind] of [
    ['runs-on: ubuntu-latest', 'HOSTED'],
    ['runs-on: "windows-2022" # note', 'HOSTED'],
    ['runs-on: [ubuntu-24.04-arm]', 'HOSTED'],
    ['runs-on: [self-hosted, windows]', 'SELF-HOSTED'],
    ['runs-on:\n      - self-hosted\n      - windows', 'SELF-HOSTED'],
    ['runs-on:\n    - self-hosted\n    - windows', 'SELF-HOSTED'],
    ['runs-on:\n      group: ci\n      labels: [self-hosted, linux]', 'SELF-HOSTED'],
    ['runs-on:\n      group: ci\n      labels: ubuntu-latest', 'HOSTED'],
  ]) assert.deepEqual(kinds(job(runsOn)), [kind], runsOn);
});

// Prevents: the check reports coverage that it does not have.
test('says NOT CHECKED for each form that it cannot resolve', () => {
  for (const runsOn of [
    'runs-on: ${{ vars.RUNNER }}',
    'runs-on: ${{ matrix.os }}',
    'runs-on: [self-hosted, "${{ matrix.os }}"]',
    'runs-on: my-big-runner',
    'runs-on: { labels: [self-hosted] }',
    'runs-on: [self-hosted,\n      windows]',
    'runs-on: self-hosted\n      more',
    'runs-on: *shared',
    'runs-on:\n      group: self-hosted',
    'runs-on:\n      ubuntu-latest',
    'uses: org/repo/.github/workflows/ci.yml@v1',
    'timeout-minutes: 5',
  ]) assert.deepEqual(kinds(job(runsOn)), ['NOT CHECKED'], runsOn);
  for (const text of ['jobs: {a: {runs-on: ubuntu-latest}}\n', 'on: push\n', 'jobs:\n\ta:\n\t\truns-on: self-hosted\n']) {
    assert.ok(kinds(text).length && kinds(text).every(kind => kind === 'NOT CHECKED'), text);
  }
});

// Prevents: a second job, an input to a reusable workflow or a line after a block
// scalar drops out of the report.
test('reads each job, and names a runs-on line that the job walk did not read', () => {
  const text = [
    'jobs:',
    '  a:',
    '    runs-on: [self-hosted]',
    '    steps:',
    '      - run: |',
    '          echo "runs-on: windows-latest"',
    '      - run: echo x |',
    '  b:',
    '    runs-on: macos-14',
    '  c:',
    '    uses: ./.github/workflows/x.yml',
    '    with:',
    '      runs-on: ubuntu-latest',
  ].join('\n');
  assert.deepEqual(runners(text).map(entry => [entry.job, entry.kind]),
    [['a', 'SELF-HOSTED'], ['b', 'HOSTED'], ['c', 'NOT CHECKED'], ['-', 'NOT CHECKED']]);
  assert.ok(runners(text).at(-1).value.includes('line 13'));
});

// A repository with `origin/HEAD` and one hosted workflow before the branch starts.
function repository(t) {
  const base = fs.realpathSync.native(fs.mkdtempSync(path.join(os.tmpdir(), 'vl-runners-')));
  t.after(() => fs.rmSync(base, { recursive: true, force: true }));
  write(path.join(base, '.github/workflows/old.yml'), job('runs-on: ubuntu-latest'));
  write(path.join(base, 'README.md'), 'x');
  git(base, 'init', '-q', '-b', 'main');
  const commit = () => { git(base, 'add', '-A'); git(base, '-c', 'user.name=t', '-c', 'user.email=t@example.invalid', 'commit', '-q', '-m', 'c'); };
  commit();
  git(base, 'update-ref', 'refs/remotes/origin/main', 'HEAD');
  git(base, 'symbolic-ref', 'refs/remotes/origin/HEAD', 'refs/remotes/origin/main');
  git(base, 'switch', '-q', '-c', 'work');
  return { base, commit };
}
const host = visibility => () => ({ visibility, defaultBranchRef: { name: 'main' } });
const never = () => { throw new Error('no network read is expected'); };

// Prevents: each close-out in each repository gets noise or stops.
test('no changed workflow file gives one line and reads no host data', t => {
  const { base, commit } = repository(t);
  write(path.join(base, 'README.md'), 'y');
  commit();
  assert.equal(format(report(base, never)), 'ci-runners | no changed workflow file');
});

// Prevents: the check reads only added lines, or only committed files.
test('prints each runs-on of each changed workflow file', t => {
  const { base, commit } = repository(t);
  fs.appendFileSync(path.join(base, '.github/workflows/old.yml'), '  new:\n    runs-on: [self-hosted, windows]\n');
  commit();
  write(path.join(base, '.github/workflows/untracked.yaml'), job('runs-on: windows-latest'));

  const output = format(report(path.join(base, '.github'), host('PRIVATE')));
  assert.ok(output.includes('HOSTED | .github/workflows/old.yml | job build | ubuntu-latest'), output);
  assert.ok(output.includes('SELF-HOSTED | .github/workflows/old.yml | job new | self-hosted, windows'), output);
  assert.ok(output.includes('HOSTED | .github/workflows/untracked.yaml | job build | windows-latest'), output);
  assert.ok(!output.includes('PUBLIC') && !output.includes('NOT CHECKED'), output);

  assert.ok(format(report(base, host('PUBLIC'))).includes('PUBLIC | a hosted runner is correct here'));
  const unknown = format(report(base, () => null));
  assert.ok(unknown.includes('NOT CHECKED | repository visibility'), unknown);
  assert.ok(!unknown.includes('PUBLIC |'), unknown);
});

// Prevents: an installed skill folder is a link, the script prints nothing and exits 0 (#456).
test('runs through a linked skill folder, and stops with an error outside a repository', t => {
  const { base } = repository(t);
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'vl-skill-link-'));
  const link = path.join(folder, 'vl-finish-feature');
  fs.symlinkSync(path.join(root, 'skills/vl-finish-feature'), link, 'junction');
  // Remove the link itself first, so that no cleanup can reach the skill source.
  t.after(() => { fs.unlinkSync(link); fs.rmdirSync(folder); });

  const run = spawnSync(process.execPath, [path.join(link, 'scripts/ci-runners.mjs'), base], { encoding: 'utf8' });
  assert.equal(run.status, 0, run.stderr);
  assert.equal(run.stdout.trim(), 'ci-runners | no changed workflow file');

  const outside = spawnSync(process.execPath, [script, folder], { encoding: 'utf8' });
  assert.equal(outside.status, 1);
  assert.ok(outside.stderr.startsWith('STOP: ci-runners did not run'), outside.stderr);
});

// Prevents: the step loses its command or the limits of its report.
test('vl-finish-feature gives the command, the not-ready rule and the report', () => {
  const finish = read('skills/vl-finish-feature/SKILL.md');
  for (const fact of [
    '](scripts/ci-runners.mjs)', 'scripts/ci-runners.mjs "<', '**not ready**',
    'If the script prints no output, the check did not run.', 'The comment gives the §7c result',
  ]) assert.ok(finish.includes(fact), fact);
});

// Prevents: a public repository keeps a job that runs a stranger's code on the operator's machine.
test('says not ready for a self-hosted label in a public repository only', t => {
  const { base } = repository(t);
  write(path.join(base, '.github/workflows/new.yml'), job('runs-on: [self-hosted, windows]'));
  const line = 'SELF-HOSTED IN PUBLIC | .github/workflows/new.yml job build | not ready: a public repository keeps hosted runners';
  assert.ok(format(report(base, host('PUBLIC'))).split('\n').includes(line));
  assert.ok(!format(report(base, host('PRIVATE'))).includes('IN PUBLIC'));
  assert.ok(!format(report(base, () => null)).includes('IN PUBLIC'));
  assert.ok(read('skills/vl-finish-feature/SKILL.md').includes('| `SELF-HOSTED IN PUBLIC` |'));
});
