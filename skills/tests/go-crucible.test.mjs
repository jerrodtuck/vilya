import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const slug = 'vl-crucible-go';
const skill = read('skills/' + slug + '/SKILL.md');
const python = read('skills/vl-crucible-python/SKILL.md');
const core = text => text.slice(text.indexOf('### Core prompt'), text.indexOf('### SOLID'));
const section = (text, from, to) => text.slice(text.indexOf(from), to ? text.indexOf(to) : undefined);

function files(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => entry.isDirectory()
    ? files(path.join(dir, entry.name)).map(file => path.join(entry.name, file)) : [entry.name]).sort();
}

test('Go preserves raw core/reporting bytes, shared sections and complete generated folder', () => {
  assert.equal(core(skill), core(read('skills/vl-crucible-ml/SKILL.md')));
  assert.equal(section(skill, '## Shared communication', '## Codex invocation'), section(python, '## Shared communication', '## Codex invocation'));
  assert.equal(section(skill, '## New-model recalibration'), section(python, '## New-model recalibration'));
  const source = path.join(root, 'skills', slug);
  const bundle = path.join(root, 'apps/skill-registry/content/skills', slug);
  assert.deepEqual(files(bundle), files(source));
  for (const file of files(source)) assert.deepEqual(fs.readFileSync(path.join(bundle, file)), fs.readFileSync(path.join(source, file)));
});

test('Go contract retains the guards against too strict a review', () => {
  assert.match(skill, /Do not demand slices from these three/);
  assert.match(skill, /\*\*A small command\.\*\* One `main` package can be correct/);
  assert.match(skill, /\*\*A protocol or single-purpose library\.\*\* One package can be correct/);
  assert.match(skill, /\*\*A generated package\.\*\*/);
  assert.match(skill, /a missing lint rule alone is 🟠, not proof of a violation/);
  assert.match(skill, /Move old code one slice at a time\. Do not demand a full rewrite/);
  assert.match(skill, /Pre-existing layer packages are legacy, not a regression/);
  assert.match(skill, /A file named `handler\.go` inside a\s+feature package is not a finding/);
  assert.match(skill, /so a cycle is never a finding/);
  assert.match(skill, /a read of the files of\s+another slice by path, also from a test/);
  assert.match(skill, /A change to an existing legacy feature in its present place is 🟡, not 🔴/);
  assert.match(skill, /Review each Go module as its own unit/);
  assert.match(skill, /This skill installs no tool/);
});

test('Go contract retains both boundary examples and the source labels', () => {
  assert.match(skill, /Permitted composition in `cmd\/shopd\/main\.go`[\s\S]*"example\.com\/shop\/internal\/billing"[\s\S]*"example\.com\/shop\/internal\/orders"/);
  assert.match(skill, /Prohibited inside `internal\/orders\/place\.go`[\s\S]*import "example\.com\/shop\/internal\/billing\/store"/);
  assert.match(skill, /internal\/billing\/internal\/store`, so that the compiler refuses the import/);
  assert.match(skill, /A rule marked\s+\*\*Vilya convention\*\* has no go\.dev source/);
  assert.ok(skill.split('Vilya convention').length >= 7);
  for (const url of ['https://go.dev/doc/modules/layout', 'https://go.dev/ref/spec#Import_declarations',
    'https://pkg.go.dev/cmd/go#hdr-Internal_packages', 'https://go.dev/wiki/CodeReviewComments#interfaces',
    'https://golangci-lint.run/docs/linters/configuration/']) assert.ok(skill.includes(url), url);
});
