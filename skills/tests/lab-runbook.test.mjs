// Runbook facts against the engine (#430, tests R1-R3 and R9-R12). The runbook is docs/lab/RUNBOOK.md.
// These are source checks. They do not prove a live run on a slot.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const engine = join(repo, 'skills', 'vl-lab', 'resources', 'test-vm');
const runbook = readFileSync(join(repo, 'docs', 'lab', 'RUNBOOK.md'), 'utf8');

function engineFiles(directory = engine, prefix = '') {
  return readdirSync(directory, { withFileTypes: true }).flatMap(entry =>
    entry.isDirectory() ? engineFiles(join(directory, entry.name), `${prefix}${entry.name}/`) : [`${prefix}${entry.name}`]);
}
// The names in a PowerShell param( ... ) block, found by balanced parentheses.
function paramNames(file) {
  const text = readFileSync(join(engine, file), 'utf8');
  const start = text.search(/\bparam\s*\(/i);
  assert.ok(start >= 0, `${file} has a param block`);
  let depth = 0, end = start;
  for (let i = text.indexOf('(', start); i < text.length; i++) {
    if (text[i] === '(') depth++;
    if (text[i] === ')' && --depth === 0) { end = i; break; }
  }
  return new Set([...text.slice(start, end).matchAll(/\$([A-Za-z][A-Za-z0-9]*)\s*(?:=|,|\r?\n|$)/g)].map(m => m[1].toLowerCase()));
}
const commands = [...runbook.matchAll(/```powershell\r?\n([\s\S]*?)```/g)].flatMap(m => m[1].split(/\r?\n/)).filter(line => /\.ps1\b/.test(line));

test('R1 each .ps1 name in the runbook is a file in the engine folder', () => {
  const names = [...new Set([...runbook.matchAll(/[$A-Za-z0-9_.\\/-]*?([A-Za-z0-9_-]+\.ps1)\b/g)].map(m => m[0].replace(/^\$lab[\\/]/, '').replaceAll('\\', '/')))];
  assert.ok(names.length >= 3, `runbook names scripts (${names})`);
  const files = engineFiles();
  for (const name of names) {
    const found = name.includes('/') ? files.includes(name) : files.some(file => file === name || file.endsWith(`/${name}`));
    assert.ok(found, `${name} is in ${engine}`);
  }
  assert.ok(existsSync(join(engine, 'Invoke-LabTest.ps1')) && existsSync(join(engine, 'Reset-LabSlot.ps1')));
});

test('R2 each parameter in the runbook commands is in the param block of the script that it calls', () => {
  assert.ok(commands.length >= 3, 'the runbook has the check, the run and the reset commands');
  const options = runbook.split(/\r?\n/).filter(line => /^- `-[A-Za-z]+/.test(line)).map(line => line.match(/`(-[A-Za-z]+)/)[1]);
  assert.ok(options.length >= 3, 'the runbook lists the run options');
  for (const line of [...commands, ...options.map(option => `Invoke-LabTest.ps1 ${option}`)]) {
    const script = line.match(/([A-Za-z0-9-]+\.ps1)/)[1];
    const allowed = paramNames(script);
    const used = [...line.slice(line.indexOf(script) + script.length).matchAll(/(?:^|\s)-([A-Za-z]+)/g)].map(m => m[1]);
    for (const parameter of used) assert.ok(allowed.has(parameter.toLowerCase()), `${script} has -${parameter} (line: ${line.trim()})`);
  }
  for (const flag of ['CheckOnly', 'ScenarioPath', 'PayloadPath', 'Slot', 'ScenarioTimeoutSeconds', 'Issue']) {
    assert.ok(paramNames('Invoke-LabTest.ps1').has(flag.toLowerCase()), `Invoke-LabTest.ps1 keeps -${flag}`);
  }
  assert.match(runbook, /Reset-LabSlot\.ps1" -Slot \$slot/);
});

// The lab values are in a settings file on the lab computer (#500). Public files hold none (#430 comment 8297845732).
const guid = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i;

test('R3 the runbook holds no lab value and names the settings place', () => {
  assert.doesNotMatch(runbook, guid);
  assert.doesNotMatch(runbook, /\d\s*GB\b/, 'no free-space number of one host');
  assert.doesNotMatch(runbook, /-Slot \d/, 'no slot number of one lab');
  assert.match(runbook, /%LOCALAPPDATA%\\Vilya\\Lab\\lab-slots\.json/);
});

test('R11 the lab example and scripts hold no ID and read no settings file of the repository', () => {
  for (const file of ['Invoke-LabTest.ps1', 'LabTest.Cycle.ps1', 'Test-TestVmLabTest.ps1', 'Test-TestVmInstallerExample.ps1', 'examples/installer/scenario.ps1']) {
    const text = readFileSync(join(engine, file), 'utf8');
    assert.doesNotMatch(text, guid, file);
    assert.doesNotMatch(text, /PSScriptRoot\s+'lab-slots\.json'/, file);
  }
  assert.equal(existsSync(join(engine, 'lab-slots.json')), false);
});

test('R12 the runbook says that the slot check passes first', () => {
  assert.match(runbook, /The slot check must pass before a run\./);
  assert.match(runbook, /"\$lab\\Test-TestVmLabSlots\.ps1"/);
});

test('R9 the agent rules follow the lab session rule and link it instead of a copy', () => {
  assert.match(runbook, /A worker and the orchestrator start no lab run\./);
  assert.match(runbook, /\]\(https:\/\/github\.com\/jerrodtuck\/vilya\/blob\/master\/skills\/vl-lab\/references\/lab-session\.md\)/);
  assert.ok(existsSync(join(repo, 'skills', 'vl-lab', 'references', 'lab-session.md')));
  assert.doesNotMatch(runbook, /Lab session for <owner\/repo>/);
});

test('R10 the runbook puts run files in local\\lab of the main clone, and none in the user profile', () => {
  assert.match(runbook, /`local\\lab\\<slot>-<UTC time>` in the main clone/);
  assert.doesNotMatch(runbook, /Vilya\\Lab\\runs|\$HOME\\lab-payload/);
  assert.match(runbook, /%LOCALAPPDATA%\\Vilya\\Lab\\resets/);
});
