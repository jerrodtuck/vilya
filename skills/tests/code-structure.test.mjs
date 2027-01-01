// #481: one shared text holds the code structure rules, and each crucible applies it.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const slugs = fs.readdirSync(path.join(root, 'skills')).filter(s => s.startsWith('vl-crucible-')).sort();
const crucible = slug => read(`skills/${slug}/SKILL.md`);
const LINK = '[code structure rules](../vl-handoff/references/code-structure.md)';
const group = (text, number) => text.split('\n## Automated checks and Crucible judgment\n')[1]
  .match(new RegExp(`^${number}\\. \\*\\*[^\\n]*$`, 'm'))[0];

test('each crucible links the shared rules and keeps no copy of the limits', () => {
  assert.equal(slugs.length, 7);
  for (const slug of slugs) {
    const text = crucible(slug);
    const item = text.split('### Structural non-negotiables')[1].split('\n2. ')[0];
    assert.ok(item.includes(`1. Apply the ${LINK}`), slug + ': link in item 1');
    for (const rule of ['One feature in one package or folder is a correct slice',
      'A `Crucible variant` row with text other than the variant name is a finding',
      'With the argument `audit`, run the audit mode']) assert.ok(item.includes(rule), slug + ': ' + rule);
    assert.doesNotMatch(text, /\b400\b|\b60\b|~\s?1k\b/, slug);
    const brownfield = text.split('\n## Brownfield clause')[1].split('\n## ')[0];
    assert.ok(brownfield.includes('apply to legacy code too, through their ratchet'), slug + ': brownfield');
  }
});

test('no crucible, README or canon text exempts a small command or a single script', () => {
  const sources = [...slugs.map(s => `skills/${s}/SKILL.md`), 'README.md', 'docs/project-tracking/GITHUB-PROJECTS.md'];
  for (const source of sources) {
    assert.doesNotMatch(read(source), /small\s+(?:`main`\s+)?command|single-purpose\s+script|artificial\s+packages/i, source);
  }
});

test('file and function length are enforced checks and not advisory signals', () => {
  for (const slug of slugs) {
    const text = crucible(slug);
    assert.match(group(text, 1), /enforce the file length and function length limits/, slug);
    assert.doesNotMatch(group(text, 2), /file growth|size guidance|file length|function length/i, slug);
  }
});

test('the three check groups are the same text in each crucible', () => {
  for (const number of [1, 2, 3]) {
    for (const slug of slugs) assert.equal(group(crucible(slug), number), group(crucible(slugs[0]), number), `${slug} ${number}`);
  }
});

test('the shared rules hold the limits, the ratchet, the not-counted list, the exception and the audit', () => {
  const rules = read('skills/vl-handoff/references/code-structure.md');
  assert.match(rules, /\| File length \| 400 lines \|/);
  assert.match(rules, /\| Function length \| 60 body lines \|/);
  assert.match(rules, /## The ratchet[\s\S]*Shorter than at the base, still above the limit \| Pass[\s\S]*The same length or longer \| Blocker[\s\S]*Not changed by the PR \| No finding/);
  assert.match(rules, /## What is not counted[\s\S]*test files, generated files, lock files and files that hold only data/);
  for (const stack of ['go', 'python, ml', 'django', 'fastapi', 'nextjs', 'blazor']) assert.ok(rules.includes(`\n| ${stack} |`), stack);
  assert.match(rules, /`vilya-size-exception:`/);
  assert.match(rules, /\*\*Blazor, until the operator decides \(#481\):\*\* the file limit keeps its present value of about 1000 lines/);
  assert.match(rules, /the function limit counts the logic only\.\nThe returned markup is not counted in the function\. It counts in the file limit\./);
  for (const slug of ['vl-crucible-blazor', 'vl-crucible-nextjs']) assert.match(crucible(slug), /Logic inside a markup expression is a finding/, slug);
  assert.match(rules, /## The audit mode[\s\S]*Change no file, issue, label or PR\./);
});
