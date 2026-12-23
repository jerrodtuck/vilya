import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync, spawnSync } from 'node:child_process';

test('update from another repo, preserve conflicts and refuse unsafe branches', t => {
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
