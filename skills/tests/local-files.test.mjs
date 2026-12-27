import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8').replaceAll('\r\n', '\n');
const RULE = 'vl-handoff/references/local-files.md';

// Each entry through which a session writes local files. An entry without the
// link starts a session that never reads the rule (#435).
const entries = [
  'skills/vl-chip/SKILL.md', 'skills/vl-start-feature/SKILL.md', 'skills/vl-night-shift/SKILL.md',
  'skills/vl-cursor-handoff/SKILL.md', 'skills/vl-lab/SKILL.md', 'skills/vl-orch-claude/SKILL.md',
  'skills/vl-orch-codex/SKILL.md', 'skills/vl-orch-cursor/SKILL.md', 'skills/vl-arch/SKILL.md',
  'skills/vl-plan/references/planner-contract.md',
];

test('each entry links the local files rule, and both vl-chip brief sections name the local/ path', () => {
  assert.ok(fs.existsSync(path.join(root, 'skills', RULE)));
  for (const entry of entries) {
    const link = path.posix.relative(path.posix.dirname(entry), 'skills/' + RULE);
    assert.ok(read(entry).includes('](' + link + ')'), entry + ' does not link ' + link);
  }
  const chip = read('skills/vl-chip/SKILL.md');
  const briefs = {
    codex: chip.split('### Codex self-contained worker brief')[1].split('After interruption')[0],
    claude: chip.split('## 2. The self-contained brief')[1].split('## 2a.')[0],
  };
  for (const [name, body] of Object.entries(briefs)) {
    assert.ok(body.includes('absolute path of `local/` of the main clone'), name + ' brief path item');
    assert.ok(body.includes('](../' + RULE + ')'), name + ' brief rule link');
  }
});
