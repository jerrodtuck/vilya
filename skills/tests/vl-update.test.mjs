import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync, spawnSync } from 'node:child_process';

// An origin, a linked clone and one skill root, all in a temporary home.
function fixture(t) {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'vilya update '));
  t.after(() => fs.rmSync(home, { recursive: true, force: true }));
  const env = { ...process.env, HOME: home, USERPROFILE: home, GIT_CONFIG_NOSYSTEM: '1' };
  const git = (cwd, ...args) => execFileSync('git', ['-c','user.name=Test','-c','user.email=test@example.org',...args], { cwd, env, encoding: 'utf8' }).trim();
  const origin = path.join(home, 'origin');
  const clone = path.join(home, 'clone');
  const project = path.join(home, 'project');
  git(home, 'init', '-q', '-b', 'master', origin);
  git(home, 'init', '-q', project);
  const skill = name => {
    const dir = path.join(origin, 'skills', name);
    fs.mkdirSync(dir, {recursive:true});
    fs.writeFileSync(path.join(dir, 'SKILL.md'), name);
    return dir;
  };
  const helper = path.join(skill('vl-update'), 'update.cjs');
  fs.copyFileSync(new URL('../../skills/vl-update/update.cjs', import.meta.url), helper);
  git(origin, 'add', '.');
  git(origin, 'commit', '-qm', 'initial');
  git(home, 'clone', '-q', origin, clone);
  const root = path.join(home, '.agents', 'skills');
  fs.mkdirSync(root, {recursive:true});
  const entry = path.join(root, 'vl-update');
  fs.symlinkSync(path.join(clone, 'skills', 'vl-update'), entry, 'junction');
  // Keep real Git operations local, substituting only the remote identity check.
  const preload = path.join(home, 'fixture.cjs');
  fs.writeFileSync(preload, `
    const cp = require('node:child_process'), run = cp.execFileSync;
    cp.execFileSync = (cmd,args,opts) => args.join(' ') === 'remote get-url origin'
      ? 'https://github.com/jerrodtuck/vilya.git' : run(cmd,args,opts);
  `);
  const run = (...args) => spawnSync(process.execPath, [...args, path.join(entry,'update.cjs')], {cwd:project, env, encoding:'utf8'});
  const update = () => run('--require', preload);
  return { home, origin, clone, project, root, entry, git, skill, run, update };
}

test('update from another repo, preserve conflicts and refuse unsafe branches', t => {
  const { origin, clone, project, root, entry, git, skill, run, update } = fixture(t);
  assert.match(run().stderr, /Expected a linked/);
  skill('vl-new');
  git(origin, 'add', '.');
  git(origin, 'commit', '-qm', 'new skill');
  const first = update();
  assert.equal(first.status, 0, first.stderr);
  assert.match(first.stdout, /2\/2 verified, 1 new/);
  assert.match(update().stdout, /0 new/);
  assert.equal(git(project,'status','--porcelain'), '');
  const copy = path.join(root, 'vl-copy');
  fs.writeFileSync(copy, 'keep');
  skill('vl-copy');
  git(origin,'add','.');
  git(origin,'commit','-qm','conflict');
  assert.match(update().stderr, /Conflicting entry preserved/);
  assert.equal(fs.readFileSync(copy,'utf8'), 'keep');
  git(clone,'switch','-qc','work');
  assert.match(update().stderr, /Need master/);
  git(clone,'switch','-q','master');
  fs.appendFileSync(path.join(entry,'SKILL.md'), 'edit');
  assert.match(update().stderr, /clean tracked/);
  git(clone,'commit','-qam','local only');
  assert.match(update().stderr, /unpublished/);
});

// A link whose target folder is deleted after the link exists.
function deadLink(link, target) {
  fs.mkdirSync(target, { recursive: true });
  fs.symlinkSync(target, link, 'junction');
  fs.rmSync(target, { recursive: true });
}
const present = file => Boolean(fs.lstatSync(file, { throwIfNoEntry: false }));

test('remove only the dead links of retired skills after the pull', t => {
  const { home, origin, clone, root, git, skill, update } = fixture(t);
  const commit = message => { git(origin, 'add', '-A'); git(origin, 'commit', '-qm', message); };
  const retired = skill('vl-old');
  commit('add vl-old');
  assert.equal(update().status, 0);
  const at = name => path.join(root, name);
  assert.ok(present(at('vl-old')));

  deadLink(at('vl-gone-parent'), path.join(clone, 'gone', 'deeper', 'vl-gone-parent'));
  const alias = path.join(home, 'alias');
  fs.symlinkSync(clone, alias, 'junction');
  deadLink(at('vl-alias'), path.join(alias, 'skills', 'vl-alias'));
  const removed = ['vl-old', 'vl-gone-parent', 'vl-alias'];
  if (process.platform === 'win32') {
    deadLink(at('vl-case'), path.join(clone.toUpperCase(), 'SKILLS', 'vl-case'));
    removed.push('vl-case');
  }

  deadLink(at('vl-outside'), path.join(home, 'elsewhere', 'vl-outside'));
  deadLink(at('vl-sibling'), path.join(clone + '-other', 'skills', 'vl-sibling'));
  deadLink(at('other'), path.join(clone, 'skills', 'other'));
  fs.symlinkSync(path.join(clone, 'skills', 'vl-update'), at('vl-live'), 'junction');
  fs.mkdirSync(at('vl-folder'));
  fs.cpSync(retired, at('vl-copied'), { recursive: true });
  fs.writeFileSync(at('vl-file'), 'keep');
  const kept = ['vl-outside', 'vl-sibling', 'other', 'vl-live', 'vl-folder', 'vl-copied', 'vl-file', 'vl-update'];

  fs.rmSync(retired, { recursive: true });
  commit('retire vl-old');
  const result = update();
  assert.equal(result.status, 0, result.stderr);
  for (const name of removed) {
    assert.equal(present(at(name)), false, name + ' stays');
    assert.ok(result.stdout.includes('Removed dead link: ' + fs.realpathSync(root) + path.sep + name), result.stdout);
  }
  for (const name of kept) assert.ok(present(at(name)), name + ' is gone');
  assert.equal(result.stdout.match(/Removed dead link/g).length, removed.length);
  assert.ok(fs.existsSync(path.join(clone, 'skills', 'vl-update', 'SKILL.md')));
});

test('report a link that cannot be removed or read, and continue', t => {
  const { home, clone, root, update, run } = fixture(t);
  const at = name => path.join(root, name);
  for (const name of ['vl-locked', 'vl-next', 'vl-opaque', 'vl-prefixed']) deadLink(at(name), path.join(clone, 'skills', name));
  const faults = path.join(home, 'faults.cjs');
  fs.writeFileSync(faults, String.raw`
    const fs = require('node:fs'), path = require('node:path');
    const { unlinkSync, readlinkSync } = fs;
    fs.unlinkSync = file => {
      if (path.basename(file) === 'vl-locked') throw Error('EPERM: locked');
      return unlinkSync(file);
    };
    fs.readlinkSync = file => {
      if (path.basename(file) === 'vl-opaque') throw Error('EACCES: opaque');
      const target = readlinkSync(file);
      return process.platform === 'win32' && path.basename(file) === 'vl-prefixed' ? '\\\\?\\' + target : target;
    };
  `);
  const result = run('--require', path.join(home, 'fixture.cjs'), '--require', faults);
  assert.equal(result.status, 1);
  assert.match(result.stderr, /Could not remove dead link: .*vl-locked - EPERM/);
  assert.match(result.stderr, process.platform === 'win32' ? /Remove it with: cmd \/c rmdir ".*vl-locked"/ : /Remove it with: rm '.*vl-locked'/);
  assert.match(result.stderr, /Unreadable link preserved: .*vl-opaque - EACCES/);
  assert.match(result.stdout, /1\/1 verified/);
  assert.deepEqual(['vl-locked', 'vl-next', 'vl-opaque', 'vl-prefixed'].map(name => present(at(name))), [true, false, true, false]);
  assert.equal(update().status, 0);
});

test('remove nothing when the pull fails', t => {
  const { origin, clone, root, git, skill, update } = fixture(t);
  deadLink(path.join(root, 'vl-old'), path.join(clone, 'skills', 'vl-old'));
  git(clone, 'commit', '-qm', 'local only', '--allow-empty');
  skill('vl-new');
  git(origin, 'add', '.');
  git(origin, 'commit', '-qm', 'new skill');
  assert.match(update().stderr, /unpublished/);
  assert.ok(present(path.join(root, 'vl-old')));
});
