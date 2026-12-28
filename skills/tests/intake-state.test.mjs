import assert from 'node:assert/strict';
import test from 'node:test';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { initialState, reconcile, revisionOf, markEmitted, restoreState, sinceBoundary, isOwnRevision, recordExpiry, resetQuietExpiries,
  MAX_REVISIONS, QUIET_EXPIRIES_BEFORE_LONG, LONG_CHECK_SECONDS } from '../vl-orch-codex/resources/intake-state.mjs';

const issue = 'https://github.com/jerrodtuck/vilya/issues/384';
const time = '2026-10-21T12:00:00Z';
const revision = (source = 'comment:123', content = 'direction', updatedAt = time) => revisionOf({issue, source, updatedAt, content});
const tick = (state, changes = {}) => reconcile(state, {ok: true, complete: true, watermark: time, ...changes});

test('controlled clock: idle progression/cap/reset and independently scheduled active watch', () => {
  let state = initialState(), now = 0;
  const deadlines = [];
  for (let i = 0; i < 8; i++) {
    const result = tick(state); state = result.state;
    assert.deepEqual(result.wakes, []); now += result.delaySeconds; deadlines.push(now);
  }
  assert.deepEqual(deadlines, [30,150,270,570,870,1470,2070,2670]);
  const idleBefore = structuredClone(state);
  const active = tick(initialState(), {active: true});
  assert.equal(active.delaySeconds, 120);
  assert.deepEqual(state, idleBefore);
  const fresh = tick(state, {revisions:[{...revision(),mode:'dispatch'}]});
  assert.equal(fresh.delaySeconds, 30); assert.equal(fresh.state.emptyChecks, 0);
  assert.deepEqual(tick(markEmitted(fresh.state, fresh.wakes)).wakes, []);
});

test('pending survives watermark/restart; emitted is not consumed; only substantive exact ACK consumes', () => {
  const r = revision();
  const pending = tick(initialState(), {revisions:[{...r,mode:'dispatch'}]});
  assert.equal(pending.state.revisions[r.key].status, 'pending');
  const restarted = restoreState(JSON.stringify(pending.state));
  assert.equal(restarted.reconcileRequired, false);
  assert.deepEqual(tick(restarted.state, {watermark:'2026-10-22T00:00:00Z'}).wakes,[r.key]);
  const emitted = markEmitted(restarted.state, [r.key]);
  assert.equal(emitted.revisions[r.key].status,'emitted');
  const markerOnly = tick(emitted,{acknowledgments:[{key:r.key,substantive:false}]});
  assert.equal(markerOnly.state.revisions[r.key].status,'emitted');
  const consumed = tick(markerOnly.state,{acknowledgments:[{key:r.key,substantive:true}]});
  const saved = restoreState(JSON.stringify(consumed.state)).state;
  assert.deepEqual(tick(saved,{revisions:[r]}).wakes,[]);
  const edit = revision('comment:123','amended direction'); // same timestamp, changed bytes
  assert.deepEqual(tick(saved,{revisions:[{...edit,mode:'dispatch'}]}).wakes,[edit.key]);
});

test('publication ordering at adapter boundary: comment before label -> candidate -> source ACK -> restart silence', () => {
  // Normalized adapter fixture follows the documented full pending-label reconciliation.
  const normalize = (body, pending) => {
    const r = revision('comment:123',body);
    if(body.includes('<!-- vilya-handoff:v1 mode=dispatch -->')) return pending ? [{...r,mode:'dispatch'}] : [];
    return [{...r,mode:'record-only'}];
  };
  const body = '<!-- vilya-handoff:v1 mode=dispatch -->\nSettled direction';
  let result = tick(initialState(),{revisions:normalize(body,false)});
  assert.deepEqual(result.dispatchCandidates,[]);
  // The label adapter reads complete pending source comments even beyond its watermark.
  result = tick(result.state,{revisions:normalize(body,true),watermark:'2026-10-22T00:00:00Z'});
  const r = revision('comment:123',body);
  assert.deepEqual(result.dispatchCandidates,[r.key]);
  result = tick(markEmitted(result.state,result.wakes),{acknowledgments:[{key:r.key,substantive:true}]});
  const restarted = restoreState(JSON.stringify(result.state)).state;
  assert.deepEqual(tick(restarted,{revisions:normalize(body,true)}).wakes,[]);
  for(const record of ['unmarked direction','<!-- vilya-handoff:v1 mode=record-only -->\nRecord']) {
    assert.deepEqual(tick(initialState(),{revisions:normalize(record,true)}).dispatchCandidates,[]);
  }
});

test('parked answer and edited old comment are visible across overlapping time boundary', () => {
  const question = revision('parked:comment:4','pending question');
  const first = tick(initialState(),{revisions:[question]});
  const state = markEmitted(first.state,first.wakes);
  assert.deepEqual(tick(state,{revisions:[question]}).wakes,[]);
  const updated = '2026-10-21T12:02:00Z';
  const answer = revision('parked:comment:5','required ruling',updated);
  const edit = revision('parked:comment:4','question amended',updated);
  const result = tick(state,{revisions:[answer,edit],watermark:updated});
  assert.deepEqual(result.wakes,[answer.key,edit.key]);
  assert.equal(sinceBoundary(result.state.watermark),'2026-10-21T12:01:59.000Z');
  assert.deepEqual(tick(markEmitted(result.state,result.wakes),{revisions:[answer,edit]}).wakes,[]);
});

test('partial pagination/API failures preserve state; provider backoff overrides cadence', () => {
  const state = tick(initialState()).state;
  for(const failure of [{ok:false},{complete:false}]) {
    const result=tick(state,{...failure,revisions:[revision()],watermark:'2026-10-22T00:00:00Z',retryAfterSeconds:900});
    assert.deepEqual(result.state,state); assert.deepEqual(result.wakes,[]);
    assert.equal(result.delaySeconds,900); assert.equal(result.retry,true);
  }
  assert.equal(tick(state,{minimumSeconds:180}).delaySeconds,180);
});

test('simulated watcher loss restores saved emissions; corrupt state requests bounded reconciliation', () => {
  const r=revision();const result=tick(initialState(),{revisions:[r]});
  const saved=JSON.stringify(markEmitted(result.state,result.wakes));
  // Loss of host process, then one reconciliation before re-arm. This is not host wake evidence.
  const recovered=restoreState(saved);
  assert.deepEqual(tick(recovered.state,{revisions:[r]}).wakes,[]);
  for(const raw of ['broken',JSON.stringify({version:2}),JSON.stringify({...initialState(),revisions:{bad:{status:'consumed'}}})]) {
    const lost=restoreState(raw);assert.equal(lost.reconcileRequired,true);
    assert.deepEqual(tick(lost.state,{revisions:[r]}).wakes,[r.key]);
  }
});

test('capacity never evicts pending work and retirement requires durable consumption', () => {
  const r=revision();const pending=tick(initialState(),{revisions:[r]}).state;
  assert.throws(()=>tick(pending,{retiredIssues:[issue]}),/unconsumed/);
  const consumed=tick(pending,{acknowledgments:[{key:r.key,substantive:true}]}).state;
  assert.deepEqual(tick(consumed,{retiredIssues:[issue]}).state.revisions,{});
  const full=initialState();
  for(let i=0;i<MAX_REVISIONS;i++){const entry=revision(`comment:${i}`);full.revisions[entry.key]={...entry,mode:'record-only',status:'pending'};}
  const before=JSON.stringify(full);
  assert.throws(()=>tick(full,{revisions:[revision('overflow')]}),/capacity/);
  assert.equal(JSON.stringify(full),before);
});

// Failure named: the backoff starts again at 30 seconds at each restart of the host tool.
test('restart: a restored state continues at its saved step; only a newly actionable revision sets it back', () => {
  let state = initialState();
  for (let i = 0; i < 4; i++) state = tick(state).state;
  const restarted = restoreState(JSON.stringify(state));
  assert.equal(restarted.reconcileRequired, false);
  assert.equal(restarted.state.emptyChecks, 4);
  const quiet = tick(restarted.state);
  assert.equal(quiet.delaySeconds, 300); assert.equal(quiet.state.emptyChecks, 5);
  const gate = revision('parked:comment:9', 'unchanged gate');
  const emitted = markEmitted(tick(quiet.state, {revisions:[gate]}).state, [gate.key]);
  const again = tick(restoreState(JSON.stringify(emitted)).state, {revisions:[gate]});
  assert.deepEqual(again.wakes, []); assert.equal(again.delaySeconds, 30); assert.equal(again.state.emptyChecks, 1);
  const stepped = tick(tick(again.state, {revisions:[gate]}).state, {revisions:[gate]});
  assert.equal(stepped.delaySeconds, 120); assert.equal(stepped.state.emptyChecks, 3);
  const fresh = tick(stepped.state, {revisions:[{...revision('comment:77', 'new handoff'), mode:'dispatch'}]});
  assert.equal(fresh.delaySeconds, 30); assert.equal(fresh.state.emptyChecks, 0);
});

// Failure named: the seat stays in the longer check with work pending.
test('quiet expiries: four give the mode long; a new revision, a dispatch or an operator message gives fast and the count 0', () => {
  assert.equal(QUIET_EXPIRIES_BEFORE_LONG, 4); assert.equal(LONG_CHECK_SECONDS, 3600);
  let state = initialState();
  const modes = [];
  for (let i = 0; i < 5; i++) {
    state = tick(state).state; // unchanged checks do not change the count
    const result = recordExpiry(state); state = result.state; modes.push(result.mode);
  }
  assert.deepEqual(modes, ['fast','fast','fast','long','long']);
  assert.equal(state.quietExpiries, 4);
  const restarted = restoreState(JSON.stringify(state)).state;
  assert.equal(recordExpiry(restarted).mode, 'long');
  const fresh = tick(restarted, {revisions:[{...revision('comment:88', 'new handoff'), mode:'dispatch'}]});
  assert.equal(fresh.state.quietExpiries, 0); assert.deepEqual(fresh.wakes.length, 1);
  assert.equal(recordExpiry(fresh.state).mode, 'fast');
  assert.deepEqual(resetQuietExpiries(restarted), {state:{...restarted, quietExpiries:0}, mode:'fast'});
  assert.equal(restarted.quietExpiries, 4); // pure: the input is unchanged
  // A failed check is not a board change and is not a quiet expiry.
  assert.equal(tick(restarted, {ok:false}).state.quietExpiries, 4);
  const own = revision('comment:501', 'own write');
  assert.equal(tick(restarted, {revisions:[{...own, own:true}]}).state.quietExpiries, 4);
});

// Failure named: each existing seat state becomes invalid after the update.
test('old state: a state file without the count of quiet expiries loads with the count 0 and no reconciliation', () => {
  const r = revision();
  const current = markEmitted(tick(tick(initialState()).state, {revisions:[r]}).state, [r.key]);
  const { quietExpiries, ...old } = tick(tick(current, {revisions:[r]}).state, {revisions:[r]}).state;
  assert.equal(Object.hasOwn(old, 'quietExpiries'), false);
  const loaded = restoreState(JSON.stringify(old));
  assert.equal(loaded.reconcileRequired, false);
  assert.deepEqual(loaded.state, {...old, quietExpiries:0});
  assert.equal(loaded.state.emptyChecks, 2);
  assert.deepEqual(tick(loaded.state, {revisions:[r]}).wakes, []);
  // An adapter that passes an old state object directly gets the same results.
  assert.equal(tick(old, {revisions:[r]}).delaySeconds, tick(loaded.state, {revisions:[r]}).delaySeconds);
  assert.equal(recordExpiry(old).state.quietExpiries, 1);
  for (const bad of [-1, 5, 1.5, '2', null]) {
    assert.equal(restoreState(JSON.stringify({...old, quietExpiries:bad})).reconcileRequired, true);
  }
});

// Failure named: the watch hides a change of another seat. This is the most serious failure of #447.
test('own writes: an exact own comment or label change is consumed; one more foreign difference is reported', () => {
  const own = {kind:'comment', id:501, updatedAt:time, body:'ACK by this seat'};
  assert.equal(isOwnRevision({change:own, observed:{id:501, updatedAt:time, body:'ACK by this seat'}}), true);
  // Each seat posts with one account. A later edit of the same comment is not the seat's own revision.
  assert.equal(isOwnRevision({change:own, observed:{id:501, updatedAt:'2026-10-21T12:00:09Z', body:'ACK by this seat'}}), false);
  assert.equal(isOwnRevision({change:own, observed:{id:501, updatedAt:time, body:'ACK by this seat, amended by another seat'}}), false);
  assert.equal(isOwnRevision({change:own, observed:{id:502, updatedAt:time, body:'ACK by this seat'}}), false);

  const before = {labels:['plan:ready','type:feature'], state:'open', body:'Scope'};
  const change = {kind:'issue', addLabels:['needs:decision'], removeLabels:['plan:ready']};
  assert.equal(isOwnRevision({before, change, observed:{labels:['type:feature','needs:decision'], state:'open', body:'Scope'}}), true);
  // Another seat added handoff:pending between this seat's write and its read.
  assert.equal(isOwnRevision({before, change, observed:{labels:['type:feature','needs:decision','handoff:pending'], state:'open', body:'Scope'}}), false);
  assert.equal(isOwnRevision({before, change, observed:{labels:['needs:decision'], state:'open', body:'Scope'}}), false);
  assert.equal(isOwnRevision({before, change, observed:{labels:['type:feature','needs:decision'], state:'open', body:'Scope amended'}}), false);
  assert.equal(isOwnRevision({before, change, observed:{labels:['type:feature','needs:decision'], state:'closed', body:'Scope'}}), false);
  const close = {kind:'issue', set:{state:'closed', merged:true}};
  const pr = {labels:[], state:'open', merged:false};
  assert.equal(isOwnRevision({before:pr, change:close, observed:{labels:[], state:'closed', merged:true}}), true);
  assert.equal(isOwnRevision({before:pr, change:close, observed:{labels:['handoff:pending'], state:'closed', merged:true}}), false);
  // Doubt is never the seat's own: no earlier content, no change, or a malformed record.
  for (const doubt of [{}, {change:{kind:'comment', updatedAt:time, body:'x'}, observed:{updatedAt:time, body:'x'}}, {change, observed:before}, {before, observed:before}, {before, change:{kind:'other'}, observed:before},
    {before, change:{kind:'issue', set:{labels:[]}}, observed:before}, {before:{state:'open'}, change, observed:before}]) {
    assert.equal(isOwnRevision(doubt), false);
  }

  const mine = revision('comment:501', 'ACK by this seat'), foreign = revision('labels', 'handoff:pending,needs:decision');
  const handoff = {...revision('comment:400', 'handoff'), mode:'dispatch'};
  const start = markEmitted(tick(initialState(), {revisions:[handoff]}).state, [handoff.key]);
  const result = tick(start, {revisions:[{...mine, own:true}, foreign]});
  assert.deepEqual(result.wakes, [foreign.key]);
  assert.equal(result.state.revisions[mine.key].status, 'consumed');
  assert.equal(result.state.revisions[handoff.key].status, 'emitted'); // an own write is no ACK of another source
  const quiet = tick(start, {revisions:[{...mine, own:true}]});
  assert.deepEqual(quiet.wakes, []); assert.equal(quiet.state.emptyChecks, start.emptyChecks + 1);
  assert.deepEqual(tick(restoreState(JSON.stringify(quiet.state)).state, {revisions:[mine]}).wakes, []);
});

test('shared contract/helper and callers resolve in canonical and generated complete folders', () => {
  const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');
  for(const prefix of ['skills','apps/skill-registry/content/skills']) {
    const base=path.join(root,prefix);
    for(const file of ['references/board-intake.md','resources/intake-state.mjs']) {
      assert.equal(fs.readFileSync(path.join(base,'vl-orch-codex',file),'utf8'),fs.readFileSync(path.join(root,'skills/vl-orch-codex',file),'utf8'));
    }
    for(const slug of ['vl-arch','vl-orch-codex','vl-orch-cursor','vl-orch-claude','vl-plan-codex','vl-plan-claude','vl-chip']) {
      const manifest=fs.readFileSync(path.join(base,slug,'SKILL.md'),'utf8');
      const target=manifest.match(/\]\(([^)]+board-intake\.md)\)/)?.[1];
      assert.ok(target,slug); assert.ok(fs.existsSync(path.resolve(base,slug,target)),slug);
    }
  }
});
