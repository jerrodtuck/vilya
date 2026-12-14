// Pure normalized policy. Host adapters own evidence, authority, IO and persistence.
export const DELAYS = Object.freeze([30, 120, 300, 600, 1200, 2700]);
const statuses = new Set(['pending', 'accepted', 'action-verified', 'blocker-verified']);
export function initialState() {
  return { version: 1, step: 0, request: null };
}
export function restoreState(value) {
  const valid = value?.version === 1 && Number.isInteger(value.step)
    && value.step >= 0 && value.step < DELAYS.length
    && (value.request === null || (typeof value.request?.key === 'string'
      && value.request.key.length > 0 && statuses.has(value.request.status)));
  return { state: valid ? structuredClone(value) : initialState(), reconcileRequired: !valid };
}
export function classify(observation) {
  if (observation.paused === true) return 'paused';
  if (observation.ok !== true || observation.complete !== true) return 'unknown';
  if (observation.decision === true || observation.dependency === true) return 'decision-dependency';
  if (observation.healthyWorker === true || observation.active === true) return 'healthy-active';
  if (observation.scopeComplete === true) return 'complete';
  if (observation.inactiveVerified === true && observation.nextEligibleAuthorized === true) return 'verified-idle';
  return 'unknown';
}
export function reconcile(state, observation) {
  const restored = restoreState(state);
  const next = restored.state;
  const classification = classify(observation);
  if (['paused', 'complete', 'decision-dependency'].includes(classification)) {
    return { state: next, classification, delaySeconds: null, reconcileRequired: restored.reconcileRequired };
  }
  const successful = observation.ok === true && observation.complete === true;
  if (successful && observation.relevantActivity === true) next.step = 0;
  const delaySeconds = Math.max(DELAYS[next.step],
    Number.isFinite(observation.minimumSeconds) ? Math.max(0, observation.minimumSeconds) : 0,
    Number.isFinite(observation.retryAfterSeconds) ? Math.max(0, observation.retryAfterSeconds) : 0);
  if (successful && observation.relevantActivity !== true) next.step = Math.min(next.step + 1, DELAYS.length - 1);
  return { state: next, classification, delaySeconds, reconcileRequired: restored.reconcileRequired };
}
export function requestKey({ scope, target, action, revision }) {
  const parts = [scope, target, action, revision];
  if (parts.some(part => typeof part !== 'string' || !part.trim())) throw new Error('Exact request identity required');
  return JSON.stringify(parts);
}
export function recordRequest(state, key, { reconciled = false } = {}) {
  const restored = restoreState(state);
  if (restored.reconcileRequired) throw new Error('Reconcile missing or corrupt state before sending');
  const previous = restored.state.request;
  if (previous?.key === key) return { state: restored.state, send: false };
  if (previous && !reconciled) return { state: restored.state, send: false, reconcileRequired: true };
  if (typeof key !== 'string' || !key) throw new Error('Request key required');
  restored.state.request = { key, status: 'pending' };
  return { state: restored.state, send: true };
}
export function verifyRequest(state, key, status, evidence) {
  const restored = restoreState(state);
  if (restored.reconcileRequired || restored.state.request?.key !== key) throw new Error('Unknown pending request');
  if (!statuses.has(status) || status === 'pending') throw new Error('Supported verification status required');
  if (typeof evidence !== 'string' || !evidence.trim()) throw new Error('Observed evidence required');
  const request = restored.state.request;
  if (request.status.endsWith('-verified')) return restored.state;
  request.status = status;
  request.evidence = evidence;
  return restored.state;
}
