// #483: one result table and one pass rule for the seven crucibles and their callers.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const slugs = fs.readdirSync(path.join(root, 'skills')).filter(s => s.startsWith('vl-crucible-')).sort();
const crucible = slug => read(`skills/${slug}/SKILL.md`);
const caller = slug => read(`skills/${slug}/SKILL.md`);
const REF = '../vl-handoff/references/code-structure.md';
const TABLE = `[result table](${REF}#results)`;
const PASS = `A PR opens and merges at \`Ready\`, as the ${TABLE} says.`;
const VARIANT = 'Run the skill that the **Crucible variant** row of the Repo config names. '
  + 'If the row is blank or names no installed skill, stop and report it.';

// A section runs from its heading to the next heading of the same or a higher level.
function section(text, heading) {
  const level = heading.indexOf(' ');
  const rest = text.split(`\n${heading}\n`)[1];
  assert.ok(rest, `missing section: ${heading}`);
  return rest.split(new RegExp(`\\n#{1,${level}} `))[0].replace(/\n---\s*$/, '').trim();
}

function assertSame(label, part) {
  const first = part(crucible(slugs[0]));
  assert.ok(first, label);
  for (const slug of slugs) assert.equal(part(crucible(slug)), first, `${slug}: ${label}`);
}

test('each shared section is the same text in the seven crucibles', () => {
  assert.equal(slugs.length, 7);
  for (const heading of ['## Shared communication', '### Core prompt',
    '### How to report — severity, then the refactor', '## New-model recalibration']) {
    assertSame(heading, text => section(text, heading));
  }
  assertSame('lead of the bar', text => section(text, '## The bar (refactor lens, not a rubber stamp)').split('\n')[0]);
  const blank = 'Blank/missing means **unknown**, not `none` or `n/a`';
  for (const slug of slugs) {
    const baseline = section(crucible(slug), '## Component baseline — review the repo policy');
    assert.ok(baseline.replace(/\s+/g, ' ').includes(blank), `${slug}: blank Component baseline`);
  }
  // Go keeps a short Component baseline. The other six share the section, but for one Python phrase.
  const shared = slug => section(crucible(slug), '## Component baseline — review the repo policy')
    .replace(/For (backend-only or ML-only|library-only or CLI\/job-only)[^.]*\./s, '<scope>')
    .replace(/\s+/g, ' ');
  const full = slugs.filter(s => s !== 'vl-crucible-go');
  for (const slug of full) assert.equal(shared(slug), shared(full[0]), `${slug}: Component baseline`);
});

test('no crucible states a result rule of its own', () => {
  for (const slug of slugs) {
    const text = crucible(slug);
    assert.doesNotMatch(text, /Not a pass\/fail gate|Do not emit a verdict/i, slug);
    assert.doesNotMatch(text, /\bReady\b|Repair first|Needs rework|[Mm]erge waits|Withhold/, slug);
    assert.ok(section(text, '### How to report — severity, then the refactor').includes(TABLE), slug);
    assert.ok(text.includes(`${REF}#rules-for-each-stack-with-a-database`), `${slug}: database rule`);
  }
});

test('the shared file gives the three results and the database rule', () => {
  const rules = read('skills/vl-handoff/references/code-structure.md');
  const results = section(rules, '## Results');
  const names = results.split('\n').filter(l => l.startsWith('| ')).slice(2).map(l => l.split('|')[2].trim());
  assert.deepEqual(names, ['`Ready`', '`Repair first`', '`Needs rework`']);
  assert.equal(results.split('Ready after blockers').length, 2, 'the earlier name occurs one time');
  assert.match(section(rules, '## Rules for each stack with a database'), /applied migration is a 🔴 Blocker/);
});

test('each caller states the one pass rule by its link and names no variant', () => {
  for (const slug of ['vl-finish-feature', 'vl-start-feature', 'vl-chip', 'vl-merge-pr', 'vl-cursor-handoff']) {
    const text = caller(slug);
    assert.ok(text.includes(PASS), `${slug}: pass rule`);
    assert.doesNotMatch(text, /vl-crucible-/, `${slug}: variant name`);
    assert.doesNotMatch(text,
      /Ready after blockers|with no blockers|blockers (are )?fixed|reads \*\*Ready\*\*|until (merge-readiness is )?`?Ready/i,
      `${slug}: own pass rule`);
    if (slug !== 'vl-merge-pr') assert.ok(text.includes(VARIANT), `${slug}: Crucible variant row`);
  }
  assert.match(caller('vl-finish-feature'), /This run, after the rebase, is the required run\./);
});

// A new line about the result in a caller needs an entry here, so a second pass rule cannot arrive unseen.
const resultLines = {
  'vl-chip': ['crucible gate gives `Ready`, it opens'],
  'vl-merge-pr': ['crucible signal `Ready`, small or mechanical diff',
    'carries a crucible signal of `Ready`.', 'crucible Ready.'],
};

test('no caller has a second line about the result', () => {
  for (const slug of ['vl-finish-feature', 'vl-start-feature', 'vl-chip', 'vl-merge-pr', 'vl-cursor-handoff']) {
    for (const line of caller(slug).replaceAll(PASS, '').split('\n')) {
      if (!/\bReady\b|Repair first|Needs rework|\u{1F534}|\u{1F7E0}/u.test(line)) continue;
      assert.ok((resultLines[slug] ?? []).some(allowed => line.includes(allowed)), `${slug}: ${line}`);
    }
  }
});

test('no skill selects the crucible by the stack', () => {
  const skills = fs.readdirSync(path.join(root, 'skills')).filter(s => s.startsWith('vl-'));
  for (const slug of skills) assert.doesNotMatch(caller(slug), /vl-crucible-<stack>/, slug);
});

test('no crucible has a sibling list and README lists the seven variants', () => {
  for (const slug of slugs) {
    const others = crucible(slug).match(/vl-crucible-[a-z]+/g).filter(name => name !== slug);
    assert.deepEqual(others, [], slug);
  }
  const readme = read('README.md');
  for (const slug of slugs) assert.ok(readme.includes(`\n  - \`${slug}\`: `), slug);
});

test('the verify plan pointers name step 6 of vl-start-feature', () => {
  assert.match(caller('vl-start-feature'), /\n## 6\. Verify plan up front/);
  for (const slug of ['vl-finish-feature', 'vl-merge-pr']) {
    assert.match(caller(slug), /vl-start-feature`\)?\s+step 6\)/, slug);
    assert.doesNotMatch(caller(slug), /vl-start-feature`\)?\s+step 5/, slug);
  }
});

test('the canon Crucible variant row lists each variant in the catalog', () => {
  const row = read('docs/project-tracking/GITHUB-PROJECTS.md').split('\n')
    .find(l => l.startsWith('| **Crucible variant** |'));
  assert.deepEqual([...row.split('|')[3].matchAll(/vl-crucible-[a-z]+/g)].map(m => m[0]).sort(), slugs);
});

// #492: the leftovers of the repairs.
test('the shared file defines an unresolved check', () => {
  const results = section(read('skills/vl-handoff/references/code-structure.md'), '## Results');
  assert.ok(results.includes(
    '\n- A check is unresolved when a crucible says to keep it unresolved, or to resolve it before acceptance.\n'));
});

test('the Codex worker brief says that the earlier crucible run is optional', () => {
  assert.ok(caller('vl-chip').replace(/\s+/g, ' ')
    .includes('A run before `$vl-finish-feature` is the earlier run. It is optional.'));
});

test('the Django applied-migration rule is not an item of the 🟡 list', () => {
  const text = crucible('vl-crucible-django');
  const [before, list] = text.split('\nNon-blocking 🟡 review questions for the Django layer.');
  assert.ok(list, 'the 🟡 list');
  assert.match(before, /\nNever edit an applied migration; add a new one\. The\n[^\n]*makes this a 🔴\./);
  assert.doesNotMatch(list.split(/\n#{1,3} /)[0], /applied migration/);
});
