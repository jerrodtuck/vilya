// Runbook facts against the engine (#430, tests R1-R3). The runbook is docs/lab/RUNBOOK.md.
// These are source checks. They do not prove a live run on a slot.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const engine = join(repo, 'skills', 'vl-lab', 'resources', 'test-vm');
const runbook = readFileSync(join(repo, 'docs', 'lab', 'RUNBOOK.md'), 'utf8');
const slots = JSON.parse(readFileSync(join(engine, 'lab-slots.json'), 'utf8'));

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
  assert.match(runbook, /Reset-LabSlot\.ps1" -Slot 01/);
});

test('R3 each free-space number, slot name and baseline name in the runbook equals lab-slots.json', () => {
  const minimums = Object.values(slots.free_space_minimum_gb).map(Number);
  const numbers = [...runbook.matchAll(/(\d+(?:\.\d+)?)\s*GB\b/g)].map(m => Number(m[1]));
  assert.ok(numbers.length >= 2, 'the runbook states the free-space minimums');
  for (const n of numbers) assert.ok(minimums.includes(n), `${n} GB is a lab-slots.json minimum (${minimums})`);
  assert.match(runbook, new RegExp(`less than ${slots.free_space_minimum_gb.reserve} GB free`));
  assert.match(runbook, new RegExp(`less than ${slots.free_space_minimum_gb.return} GB free`));

  const vmNames = slots.slots.map(s => s.vm_name);
  const named = [...runbook.matchAll(/narya-lab-[A-Za-z0-9-]+/g)].map(m => m[0]);
  for (const name of named) assert.ok(vmNames.includes(name), `${name} is a slot in lab-slots.json`);
  for (const name of vmNames) assert.ok(named.includes(name), `the runbook names ${name}`);
  for (const s of slots.slots) assert.match(runbook, new RegExp(`\\| ${s.slot} \\| \`${s.vm_name}\` \\| \`${s.baseline_checkpoint_name}\` \\|`), `slot ${s.slot} row matches`);
  for (const [, number] of runbook.matchAll(/-Slot (\d+)/g)) assert.ok(slots.slots.some(s => s.slot === number), `slot ${number} is in lab-slots.json`);

  const baselines = new Set(slots.slots.map(s => s.baseline_checkpoint_name));
  const baselineNames = [...runbook.matchAll(/clean-windows-lab-admin-\d+/g)].map(m => m[0]);
  assert.ok(baselineNames.length >= 3, 'the runbook names the baseline checkpoint in the table and the manual rollback');
  for (const name of baselineNames) assert.ok(baselines.has(name), `${name} is a recorded baseline in lab-slots.json`);
  assert.match(runbook, new RegExp(`right-click the baseline checkpoint \`${[...baselines][0]}\``));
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
