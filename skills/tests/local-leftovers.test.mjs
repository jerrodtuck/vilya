import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { KNOWN_BUILD_OUTPUT, NOT_CHECKED, isKnownBuildOutput, localFolderName, report }
  from '../vl-finish-feature/scripts/local-leftovers.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const script = path.join(root, 'skills/vl-finish-feature/scripts/local-leftovers.mjs');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const git = (cwd, ...args) => execFileSync('git', ['-C', cwd, ...args], { encoding: 'utf8' });
const write = (file, text = 'x') => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, text); };

// A main clone with one worktree. `row` is the optional `Local folder` config row.
function repository(t, row = '') {
  const base = fs.realpathSync.native(fs.mkdtempSync(path.join(os.tmpdir(), 'vl-leftovers-')));
  t.after(() => fs.rmSync(base, { recursive: true, force: true }));
  const main = path.join(base, 'main');
  const tree = path.join(base, 'tree');
  write(path.join(main, '.gitignore'), '/local/\n/keep/\nnode_modules/\n*.log\n.private.json\n');
  write(path.join(main, '.worktreeinclude'), '.private.json\n');
  write(path.join(main, 'docs/project-tracking/GITHUB-PROJECTS.md'), '| Key | Value | How |\n|--|--|--|\n' + row);
  git(main, 'init', '-q');
  git(main, 'add', '.');
  git(main, '-c', 'user.name=t', '-c', 'user.email=t@example.invalid', 'commit', '-q', '-m', 'start');
  git(main, 'worktree', 'add', '-q', tree);
  return { main, tree };
}
const paths = (result, location) => result.leftovers.filter(item => item.location === location).map(item => item.path);

test('names each path outside the local folder and no known build output', t => {
  const { main, tree } = repository(t);
  write(path.join(tree, 'result.txt'));
  write(path.join(tree, 'run.log'));
  write(path.join(tree, '.private.json'), 'do-not-print');
  write(path.join(tree, 'app/node_modules/pkg/index.js'));
  write(path.join(main, 'local/evidence/1/out.txt'));
  write(path.join(main, 'stray.log'));
  const before = [main, tree].map(checkout => git(checkout, 'status', '--porcelain', '--ignored'));

  const result = report([tree]);
  assert.deepEqual(paths(result, 'worktree').sort(),
    ['.private.json', 'result.txt', 'run.log'].map(name => path.join(tree, name)).sort());
  assert.deepEqual(paths(result, 'main clone'), [path.join(main, 'stray.log')]);
  assert.equal(result.buildOutput, 1);
  assert.equal(result.leftovers.find(item => item.path.endsWith('.private.json')).kind, 'ignored, listed in .worktreeinclude');
  assert.deepEqual(result.notChecked, [NOT_CHECKED]);

  // The command prints paths only, and it changes no file.
  const run = spawnSync(process.execPath, [script, tree], { encoding: 'utf8' });
  assert.equal(run.status, 0, run.stderr);
  assert.ok(run.stdout.includes('LEFTOVER | worktree | untracked | ' + path.join(tree, 'result.txt')));
  assert.ok(run.stdout.includes('NOT CHECKED | ' + NOT_CHECKED));
  assert.ok(!run.stdout.includes('do-not-print') && !run.stdout.includes('node_modules'));
  assert.deepEqual([main, tree].map(checkout => git(checkout, 'status', '--porcelain', '--ignored')), before);
  assert.ok(fs.existsSync(path.join(tree, 'result.txt')) && fs.existsSync(path.join(main, 'local/evidence/1/out.txt')));
});

test('honors the Local folder row, and says so when it cannot check a folder', t => {
  const { main, tree } = repository(t, '| **Local folder** | `keep/` | optional |\n');
  write(path.join(main, 'keep/evidence/1/out.txt'));
  write(path.join(main, 'local/evidence/1/out.txt'));
  const orphan = path.join(main, 'keep', 'not-a-worktree');
  fs.mkdirSync(orphan);

  const gone = path.join(main, '..', 'gone');
  const result = report([gone, tree, orphan]);
  assert.equal(result.localFolder, 'keep');
  assert.deepEqual(paths(result, 'main clone'), [path.join(main, 'local') + path.sep]);
  assert.equal(result.notChecked.length, 3);
  assert.ok(result.notChecked[1].startsWith(gone) && result.notChecked[2].startsWith(orphan));

  assert.equal(localFolderName(''), 'local');
  assert.equal(localFolderName('| **Local folder** |  | optional |'), 'local');
  assert.equal(localFolderName('| Local folder | `./work\\files/` | optional |'), 'work/files');
});

test('runs through a linked skill folder', t => {
  const { tree } = repository(t);
  write(path.join(tree, 'result.txt'));
  // Installed skill folders are links. A junction needs no extra right on Windows.
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'vl-skill-link-'));
  const link = path.join(folder, 'vl-finish-feature');
  fs.symlinkSync(path.join(root, 'skills/vl-finish-feature'), link, 'junction');
  // Remove the link itself first, so that no cleanup can reach the skill source.
  t.after(() => { fs.unlinkSync(link); fs.rmdirSync(folder); });

  const run = spawnSync(process.execPath, [path.join(link, 'scripts/local-leftovers.mjs'), tree], { encoding: 'utf8' });
  assert.equal(run.status, 0, run.stderr);
  assert.ok(run.stdout.includes('LEFTOVER | worktree | untracked | ' + path.join(tree, 'result.txt')), 'no report: ' + JSON.stringify(run.stdout));
});

test('known build output has one definition, and both skills use the same check', () => {
  for (const name of ['node_modules', '.next', 'next-env.d.ts']) assert.ok(KNOWN_BUILD_OUTPUT.names.includes(name), name);
  assert.ok(isKnownBuildOutput('apps/site/node_modules/'));
  assert.ok(isKnownBuildOutput('apps/site/tsconfig.tsbuildinfo'));
  assert.ok(!isKnownBuildOutput('apps/site/results/'));

  const finish = read('skills/vl-finish-feature/SKILL.md');
  const prune = read('skills/vl-prune/SKILL.md');
  assert.ok(finish.includes('](scripts/local-leftovers.mjs)'));
  assert.ok(prune.includes('](../vl-finish-feature/scripts/local-leftovers.mjs)'));
  for (const [name, text] of [['vl-finish-feature', finish], ['vl-prune', prune]]) {
    assert.ok(text.includes('](../vl-handoff/references/local-files.md)'), name + ' links the rule');
    assert.ok(text.includes('scripts/local-leftovers.mjs "<'), name + ' gives the command');
    assert.ok(text.includes('NOT CHECKED'), name + ' requires the coverage limit in the report');
    // A second list in a skill would drift from the script.
    for (const entry of [...KNOWN_BUILD_OUTPUT.names, ...KNOWN_BUILD_OUTPUT.suffixes]) {
      assert.ok(!text.includes('`' + entry + '`'), name + ' repeats the build output entry ' + entry);
    }
  }
  // vl-prune reports only: the decision on #437 keeps its removal behavior.
  const section = prune.split('## 4a.')[1].split('\n## ')[0];
  assert.ok(section.includes('copies nothing'));
  assert.ok(section.includes('changes no verdict'));
});
