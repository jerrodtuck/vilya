import test from 'node:test';
import assert from 'node:assert/strict';
import { initialState, restoreState, classify, reconcile, requestKey, recordRequest, verifyRequest }
  from '../vl-progress-watch/resources/progress-state.mjs';

const idle = { ok: true, complete: true, inactiveVerified: true, nextEligibleAuthorized: true };
test('verified current work wins over inactivity; incomplete health and silence remain unknown', () => {
  assert.equal(classify({ ...idle, healthyWorker: true }), 'healthy-active');
  assert.equal(classify({ ...idle, active: true }), 'healthy-active');
  assert.equal(classify({ ...idle, complete: false, healthyWorker: true }), 'unknown');
  assert.equal(classify({ ok: true, complete: true, old: true, silent: true }), 'unknown');
  assert.equal(classify(idle), 'verified-idle');
  assert.equal(classify({ ...idle, nextEligibleAuthorized: false }), 'unknown');
  assert.equal(classify({ ...idle, dependency: true }), 'decision-dependency');
  assert.equal(classify({ ok: true, complete: true, scopeComplete: true }), 'complete');
});
test('independent oversight delays cap, reset for activity and honor provider limits', () => {
  let state = initialState();
  const observed = [];
  for (let index = 0; index < 8; index++) {
    const result = reconcile(state, idle);
    observed.push(result.delaySeconds);
    state = result.state;
  }
  assert.deepEqual(observed, [30, 120, 300, 600, 1200, 2700, 2700, 2700]);
  assert.equal(reconcile(state, { ...idle, relevantActivity: true }).delaySeconds, 30);
  assert.equal(reconcile(state, { ...idle, retryAfterSeconds: 3600 }).delaySeconds, 3600);
  assert.equal(reconcile(initialState(), { ...idle, minimumSeconds: 60 }).delaySeconds, 60);
  assert.equal(initialState().step, 0);
});
test('pause, completion and genuine gates schedule nothing; errors preserve progression', () => {
  const state = reconcile(initialState(), idle).state;
  for (const gate of [{ paused: true }, { ...idle, scopeComplete: true }, { ...idle, decision: true }]) {
    const result = reconcile(state, gate);
    assert.equal(result.delaySeconds, null);
    assert.deepEqual(result.state, state);
  }
  const dependentGate = reconcile(state, { ...idle, decision: true, active: true, healthyWorker: true });
  assert.equal(dependentGate.classification, 'decision-dependency');
  assert.equal(dependentGate.delaySeconds, null);
  const failed = reconcile(state, { ok: false, retryAfterSeconds: 900 });
  assert.equal(failed.delaySeconds, 900);
  assert.deepEqual(failed.state, state);
});
test('pending intent survives restart; accepted transport is distinct from verified work', () => {
  const key = requestKey({ scope: 'repo/board8', target: 'orch:exact-id', action: 'dispatch ranked eligible #384', revision: 'comment:1@hash' });
  const pending = recordRequest(initialState(), key);
  assert.equal(pending.send, true);
  const restarted = restoreState(JSON.parse(JSON.stringify(pending.state)));
  assert.equal(restarted.reconcileRequired, false);
  assert.equal(recordRequest(restarted.state, key).send, false);
  const accepted = verifyRequest(restarted.state, key, 'accepted', 'transport accepted');
  assert.equal(accepted.request.status, 'accepted');
  assert.equal(recordRequest(accepted, key).send, false);
  assert.equal(recordRequest(accepted, key + ':changed').reconcileRequired, true);
  const acted = verifyRequest(accepted, key, 'action-verified', 'native worker exact-id running');
  assert.equal(acted.request.status, 'action-verified');
  assert.equal(recordRequest(acted, key).send, false);
  assert.equal(verifyRequest(pending.state, key, 'blocker-verified', 'exact required ruling missing').request.status, 'blocker-verified');
  assert.throws(() => verifyRequest(accepted, key, 'action-verified', ''), /evidence/);
});
test('corrupt state requires bounded reconciliation rather than a fresh blind send', () => {
  assert.equal(restoreState({ version: 99 }).reconcileRequired, true);
  assert.equal(restoreState({ version: 1, step: NaN, request: null }).reconcileRequired, true);
  assert.throws(() => recordRequest(null, 'request'), /Reconcile/);
  assert.throws(() => requestKey({ scope: 's', target: 't', action: '', revision: 'r' }), /identity/);
});
