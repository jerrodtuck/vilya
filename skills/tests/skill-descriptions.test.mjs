// #466: each skill description must reach the slash menu as it is written.
// Text check kept for a known break (#506): the app cannot read a skill description.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const skills = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const slugs = fs.readdirSync(skills).filter(s => fs.existsSync(path.join(skills, s, 'SKILL.md')));

/** The description as written: the value on the key line plus its indented lines. */
function description(slug) {
  const text = fs.readFileSync(path.join(skills, slug, 'SKILL.md'), 'utf8').replaceAll('\r\n', '\n');
  const front = text.match(/^---\n([^]*?)\n---\n/)?.[1] ?? '';
  const found = front.match(/^description: (.*)((?:\n(?: {2}.*| *$))*)/m);
  assert.ok(found, `${slug}: description`);
  const block = /^[|>][+-]?$/.test(found[1]);
  return { block, text: `${block ? '' : found[1]}${found[2]}`.trim() };
}

test('no description has an angle bracket (failure: the menu shows HTML codes)', () => {
  assert.ok(slugs.length > 0, 'skills found');
  for (const slug of slugs) assert.doesNotMatch(description(slug).text, /[<>]/, slug);
});

test('no plain description has " #" (failure: YAML reads the rest as a comment and the text is cut)', () => {
  for (const slug of slugs) {
    const { block, text } = description(slug);
    if (!block) assert.doesNotMatch(text, /\s#/, slug);
  }
});

test('no description has a backtick or ** (failure: the slash menu and the site show the marks as text)', () => {
  for (const slug of slugs) assert.doesNotMatch(description(slug).text, /`|\*\*/, slug);
});
