// The folder set of adoption (#438), each case on a temporary git repository.
// The Windows access limit of local/private/ is a live check; CI runs on Linux.
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const script = path.join(root, 'skills/vl-handoff/scripts/local-layout.mjs');
const rule = fs.readFileSync(path.join(root, 'skills/vl-handoff/references/local-files.md'), 'utf8').replaceAll('\r\n', '\n');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const git = (cwd, ...args) => execFileSync('git', ['-C', cwd, ...args], { encoding: 'utf8' });
const write = (file, text = 'x') => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, text); };
const commit = (cwd, message) => {
  git(cwd, 'add', '.');
  git(cwd, '-c', 'user.name=t', '-c', 'user.email=t@example.invalid', 'commit', '-q', '-m', message);
};

function repository(t, { ignore = '/local/\n', row = '' } = {}) {
  const base = fs.realpathSync.native(fs.mkdtempSync(path.join(os.tmpdir(), 'vl-layout-')));
  t.after(() => fs.rmSync(base, { recursive: true, force: true }));
  const main = path.join(base, 'main');
  write(path.join(main, '.gitignore'), ignore);
  write(path.join(main, 'docs/project-tracking/GITHUB-PROJECTS.md'), '| Key | Value | How |\n|--|--|--|\n' + row);
  git(main, 'init', '-q');
  commit(main, 'start');
  return { base, main };
}
function run(cwd, entry = script) {
  const result = spawnSync(process.execPath, [entry, cwd], { encoding: 'utf8' });
  return { ...result, lines: result.stdout.trim().split('\n') };
}
const states = result => result.lines.slice(1).map(line => line.split(' | ').slice(0, 2).join(' '));

// The first-level folders of the actual rule table, read without the script's parser.
const expected = [...new Set([...rule.matchAll(/^\| `local\/([^/`]+)\/[^`]*` \|/gm)].map(m => m[1]))];
const items = (name = 'local') => [`${name}/`, ...expected.map(folder => `${name}/${folder}/`), `${name}/README.md`];

// Prevents: adoption makes the working tree dirty, or the script keeps a second folder list.
test('creates each folder of the rule table and the README, and git sees no change', t => {
  const { main } = repository(t);
  const result = run(main);
  assert.equal(result.status, 0, result.stdout + result.stderr);
  assert.ok(expected.length >= 6 && expected.includes('scratch'), expected.join());
  assert.deepEqual(states(result), items().map(item => 'CREATED ' + item));
  assert.deepEqual(fs.readdirSync(path.join(main, 'local')).sort(), [...expected, 'README.md'].sort());
  assert.equal(git(main, 'status', '--porcelain'), '');

  const text = fs.readFileSync(path.join(main, 'local/README.md'), 'utf8');
  for (const [, folder, content] of rule.matchAll(/^\| `local\/([^`]+)` \| (.*) \|$/gm)) {
    assert.ok(text.includes(`| \`local/${folder}\` | ${content} |`), folder);
  }
  assert.ok(text.includes('/skills/vl-handoff/references/local-files.md'));
  if (process.platform !== 'win32') assert.equal(fs.statSync(path.join(main, 'local/private')).mode & 0o777, 0o700);
});

// Prevents: an untracked folder appears in a repository that did not adopt the rule.
test('without the .gitignore line it writes nothing and names the line', t => {
  const { main } = repository(t, { ignore: '*.log\n' });
  const result = run(main);
  assert.equal(result.status, 0, result.stdout + result.stderr);
  assert.deepEqual(states(result), items().map(item => 'NOT CREATED ' + item));
  assert.ok(result.stdout.includes('the line /local/ is absent from .gitignore'));
  assert.ok(!fs.existsSync(path.join(main, 'local')));

  // A folder that is there is not reported as absent.
  fs.mkdirSync(path.join(main, 'local'));
  assert.deepEqual(states(run(main)), ['EXISTS local/', ...items().slice(1).map(item => 'NOT CREATED ' + item)]);
  assert.deepEqual(fs.readdirSync(path.join(main, 'local')), []);
});

// Prevents: a repeat overwrites a file or changes a folder.
test('a second run changes nothing', t => {
  const { main } = repository(t);
  run(main);
  const snapshot = () => ['.', ...fs.readdirSync(path.join(main, 'local'), { recursive: true })].sort().map(entry => {
    const full = path.join(main, 'local', entry);
    const stat = fs.statSync(full);
    return [entry, stat.mtimeMs, stat.mode, stat.isFile() ? fs.readFileSync(full, 'utf8') : ''];
  });
  const before = snapshot();
  const result = run(main);
  assert.equal(result.status, 0, result.stdout);
  assert.deepEqual(states(result), items().map(item => 'EXISTS ' + item));
  assert.deepEqual(snapshot(), before);
});

// Prevents: a changed layout replaces a README, or an old README stays without a notice.
test('keeps a README with other text or an older layout, and says which', t => {
  const { main } = repository(t);
  const file = path.join(main, 'local/README.md');
  for (const [text, note] of [
    ['my notes\n', 'it has no layout revision; not compared with the rule'],
    ['old\nLayout revision: 000000000000\n', 'it is older than the rule; not replaced'],
  ]) {
    write(file, text);
    assert.ok(run(main).stdout.includes(`EXISTS | local/README.md | ${note}`), note);
    assert.equal(fs.readFileSync(file, 'utf8'), text);
  }
});

// Prevents: a program loses access to its files in a folder that was there before.
test('does not change an existing local/private/ and says so', { skip: process.platform === 'win32' && 'mode bits' }, t => {
  const { main } = repository(t);
  const folder = path.join(main, 'local/private');
  write(path.join(folder, 'login'));
  fs.chmodSync(folder, 0o755);
  assert.ok(run(main).stdout.includes('EXISTS | local/private/ | its access was not checked'));
  assert.equal(fs.statSync(folder).mode & 0o777, 0o755);
});

// Prevents: the forbidden folder in a worktree, and folders that git tracks.
test('from a worktree it writes in the main clone; no worktree has a local/ folder', t => {
  const { base, main } = repository(t);
  const tree = path.join(base, 'tree');
  git(main, 'worktree', 'add', '-q', tree);
  const result = run(tree);
  assert.equal(result.status, 0, result.stdout);
  assert.ok(expected.every(folder => fs.existsSync(path.join(main, 'local', folder))));
  assert.ok(!fs.existsSync(path.join(tree, 'local')));

  const later = path.join(base, 'later');
  git(main, 'worktree', 'add', '-q', later);
  assert.ok(!fs.existsSync(path.join(later, 'local')));
});

// Prevents: two local folders in one repository.
test('uses the name of the Local folder row', t => {
  const { main } = repository(t, { ignore: '/keep/\n', row: '| **Local folder** | `keep/` | optional |\n' });
  assert.deepEqual(states(run(main)), items('keep').map(item => 'CREATED ' + item));
  assert.ok(!fs.existsSync(path.join(main, 'local')));
});

// Prevents: a silent run with no folders, because installers link the skill folders.
test('runs through a linked skill folder', t => {
  const { base, main } = repository(t);
  const link = path.join(base, 'linked-skills');
  fs.symlinkSync(path.join(root, 'skills'), link, 'junction');
  t.after(() => fs.rmSync(link, { force: true, recursive: false }));
  const result = run(main, path.join(link, 'vl-handoff/scripts/local-layout.mjs'));
  assert.equal(result.status, 0, result.stderr);
  assert.ok(result.stdout.includes('CREATED | local/README.md'), result.stdout);
});

// Prevents: a changed table or a blocked folder gives a partial set with no STOP.
test('stops on a layout row that it cannot read, and on a file in place of a folder', async t => {
  const { createLayout, layoutRows } = await import('../vl-handoff/scripts/local-layout.mjs');
  const { main } = repository(t);
  assert.throws(() => createLayout(main, () => {}, rule.replace('| `local/lab/` |', '| local/lab/ |')), /cannot read this layout row/);
  assert.throws(() => layoutRows('# no table\n'), /no table/);
  assert.ok(!fs.existsSync(path.join(main, 'local')));

  write(path.join(main, 'local/lab'));
  const result = run(main);
  assert.equal(result.status, 1);
  assert.match(result.lines.at(-1), /^STOP \| local-layout \| not a folder: /);
});

// Prevents: the procedure or the seat start loses the step.
test('the adoption procedure and vl-start-feature name the step', () => {
  const adoption = read('skills/vl-handoff/references/local-files-adoption.md');
  assert.ok(adoption.includes('\n## Step 3: create the folder set\n'));
  assert.ok(adoption.includes('](../scripts/local-layout.mjs)'));
  assert.ok(read('skills/vl-start-feature/SKILL.md').includes('local-files-adoption.md#step-3-create-the-folder-set'));
});
