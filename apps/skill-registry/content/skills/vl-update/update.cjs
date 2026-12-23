const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { execFileSync } = require('node:child_process');

const repo = path.dirname(path.dirname(fs.realpathSync(__dirname)));
const source = path.join(repo, 'skills');
const env = { ...process.env };
for (const key of Object.keys(env)) {
  if (/^GIT_(DIR|WORK_TREE|COMMON_DIR|INDEX_FILE|OBJECT_DIRECTORY|ALTERNATE_OBJECT_DIRECTORIES|NAMESPACE|PREFIX)$/i.test(key)) delete env[key];
}
function git(...args) {
  return execFileSync('git', args, { cwd: repo, env, encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] }).trim();
}

function linked(dest, target) {
  try {
    return fs.lstatSync(dest).isSymbolicLink() && fs.realpathSync(dest) === target;
  } catch (e) {
    if (e.code === 'ENOENT') return false;
    throw e;
  }
}

function installRoots(args) {
  const candidates = ['.agents', '.claude', '.codex', '.cursor'].map(host => path.join(os.homedir(), host, 'skills'));
  // A host may pass the original junction path even though Node resolves __dirname.
  candidates.push(path.dirname(path.dirname(process.argv[1])));
  const roots = new Set();
  for (let i = 0; i < args.length; i += 2) {
    if (args[i] !== '--root' || !args[i+1] || !path.isAbsolute(args[i+1])) throw Error('Expected --root <absolute existing directory>');
    roots.add(fs.realpathSync(args[i+1]));
  }
  for (const dir of candidates) {
    if (!fs.existsSync(dir)) continue;
    const root = fs.realpathSync(dir);
    if (fs.readdirSync(root).some(name => name.startsWith('vl-') && linked(path.join(root, name), path.join(source, name)))) roots.add(root);
  }
  for (const root of roots) {
    if ((root + path.sep).startsWith(repo + path.sep) || (repo + path.sep).startsWith(root + path.sep))
      throw Error('Install root overlaps Vilya checkout');
  }
  if (!roots.size) throw Error('No linked install found. Specify an existing custom skills directory with --root.');
  return roots;
}

function update() {
  if (fs.realpathSync(git('rev-parse', '--show-toplevel')) !== repo ||
      !/^https:\/\/github\.com\/jerrodtuck\/vilya(?:\.git)?\/?$|^(?:ssh:\/\/git@github\.com\/|git@github\.com:)jerrodtuck\/vilya(?:\.git)?$/i.test(git('remote', 'get-url', 'origin')))
    throw Error('Expected a linked jerrodtuck/vilya checkout.');
  if (git('branch', '--show-current') !== 'master' || git('status', '--porcelain', '-uno') ||
      git('ls-files', '--others', '--exclude-standard', '--', 'skills'))
    throw Error('Need master with clean tracked files and no untracked skill files.');
  const roots = installRoots(process.argv.slice(2));
  const before = git('rev-parse', 'HEAD');
  git('fetch', '--no-tags', 'origin', 'refs/heads/master');
  const after = git('rev-parse', 'FETCH_HEAD');
  if (git('merge-base', before, after) !== before) throw Error('Local master has unpublished or divergent commits. Resolve them before updating.');
  git('merge', '--ff-only', '--no-overwrite-ignore', after);
  if (git('rev-parse', 'HEAD') !== after) throw Error('Unexpected checkout revision');
  console.log(repo, before.slice(0, 12), '->', after.slice(0, 12));

  const names = git('ls-tree', '-r', '--name-only', 'HEAD', '--', 'skills').split('\n')
    .filter(file => /^skills\/vl-[a-z0-9-]+\/SKILL\.md$/.test(file)).map(file => file.split('/')[1]);
  if (!names.includes('vl-update')) throw Error('Updated catalog does not contain vl-update');
  for (const root of roots) {
    let created = 0, verified = 0;
    for (const name of names) {
      const target = path.join(source, name);
      const dest = path.join(root, name);
      if (!fs.lstatSync(target).isDirectory() || !fs.lstatSync(path.join(target, 'SKILL.md')).isFile()) throw Error('Invalid skill folder ' + target);
      if (!fs.lstatSync(dest, { throwIfNoEntry: false })) {
        fs.symlinkSync(target, dest, process.platform === 'win32' ? 'junction' : 'dir');
        created++;
      }
      if (linked(dest, target)) verified++;
      else {
        console.error('Conflicting entry preserved:', dest);
        process.exitCode = 1;
      }
    }
    console.log(root, verified + '/' + names.length, 'verified,', created, 'new links');
  }
}
try { update(); } catch (e) {
  console.error(e.message);
  process.exitCode = 1;
}
