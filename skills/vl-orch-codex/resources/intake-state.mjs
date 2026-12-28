import { createHash } from 'node:crypto';

// Pure bookkeeping. Adapters own API reads, atomic disk replacement and host output.
export const VERSION = 1;
export const IDLE_SECONDS = Object.freeze([30, 120, 120, 300, 300, 600]);
export const MAX_REVISIONS = 2048;
// After this number of quiet expiries of the host watch tool in sequence, the seat uses the longer check.
export const QUIET_EXPIRIES_BEFORE_LONG = 4;
export const LONG_CHECK_SECONDS = 3600;
export function revisionOf({ issue, source, updatedAt, content }) {
  if (![issue, source, updatedAt, content].every(value => typeof value === 'string') ||
      !issue || !source || !Number.isFinite(Date.parse(updatedAt))) {
    throw new Error('Expected stable issue/source identity, update time and exact content');
  }
  const hash = createHash('sha256').update(content, 'utf8').digest('hex');
  return { issue, source, updatedAt, hash, key: JSON.stringify([issue, source, updatedAt, hash]) };
}
export function initialState() {
  return { version: VERSION, emptyChecks: 0, quietExpiries: 0, watermark: null, revisions: {} };
}
export function restoreState(serialized) {
  try {
    const state = JSON.parse(serialized);
    // A state file from before #447 has no count. It loads with the count 0 and needs no reconciliation.
    if (state && typeof state === 'object' && !Object.hasOwn(state, 'quietExpiries')) state.quietExpiries = 0;
    if (!Number.isInteger(state.quietExpiries) || state.quietExpiries < 0 ||
        state.quietExpiries > QUIET_EXPIRIES_BEFORE_LONG) throw new Error('Invalid state');
    if (state.version !== VERSION || !Number.isInteger(state.emptyChecks) || state.emptyChecks < 0 ||
        state.emptyChecks > IDLE_SECONDS.length ||
        !(state.watermark === null || Number.isFinite(Date.parse(state.watermark))) ||
        !state.revisions || Array.isArray(state.revisions) || typeof state.revisions !== 'object' ||
        Object.keys(state.revisions).length > MAX_REVISIONS) throw new Error('Invalid state');
    for (const [key, entry] of Object.entries(state.revisions)) {
      if (!entry || !['pending', 'emitted', 'consumed'].includes(entry.status) ||
          !['dispatch', 'record-only'].includes(entry.mode) ||
          typeof entry.issue !== 'string' || typeof entry.source !== 'string' ||
          !Number.isFinite(Date.parse(entry.updatedAt)) || !/^[a-f0-9]{64}$/.test(entry.hash) ||
          key !== JSON.stringify([entry.issue, entry.source, entry.updatedAt, entry.hash])) throw new Error('Invalid revision');
    }
    return { state, reconcileRequired: false };
  } catch {
    return { state: initialState(), reconcileRequired: true };
  }
}
export function sinceBoundary(watermark) {
  return watermark === null ? null : new Date(Date.parse(watermark) - 1000).toISOString();
}

/** Complete normalized observations contain relevant revisions, substantive ACK keys and watermark.
 * Own ACKs and unchanged policy gates are excluded by the adapter.
 * own: true marks a revision that isOwnRevision proved to be the seat's own write; it causes no wake.
 * dispatch mode requires a verified marker AND pending label; defer unpublished dispatch sources.
 * active applies only to this stream. Failure/partial results are never empty successes.
 */
export function reconcile(previous, observation) {
  const state = structuredClone(previous);
  const { ok, complete, revisions = [], acknowledgments = [], watermark = state.watermark,
    active = false, retryAfterSeconds = 0, minimumSeconds = 0 } = observation;
  const delay = seconds => Math.max(seconds, minimumSeconds, retryAfterSeconds);
  if (!ok || !complete) {
    return { state, wakes: [], dispatchCandidates: [], delaySeconds: delay(active ? 120 : IDLE_SECONDS[Math.min(state.emptyChecks, 5)]), retry: true };
  }
  for (const revision of revisions) {
    const { key, issue, source, updatedAt, hash } = revision;
    if (key !== JSON.stringify([issue, source, updatedAt, hash]) ||
        !Number.isFinite(Date.parse(updatedAt)) || !/^[a-f0-9]{64}$/.test(hash)) throw new Error('Invalid normalized revision');
    if (!Object.hasOwn(state.revisions, key)) {
      state.revisions[key] = { issue, source, updatedAt, hash,
        mode: revision.mode === 'dispatch' ? 'dispatch' : 'record-only', status: 'pending' };
    }
    // The seat's own write (isOwnRevision) consumes only its exact revision. It is no ACK of another source.
    if (revision.own === true) state.revisions[key].status = 'consumed';
  }
  // Adapter validates substantive prose and the exact durable ACK marker.
  for (const ack of acknowledgments) {
    if (ack.substantive === true && Object.hasOwn(state.revisions, ack.key)) state.revisions[ack.key].status = 'consumed';
  }
  // Retirement requires durable consumption AND explicitly closed watch obligations.
  for (const issue of observation.retiredIssues ?? []) {
    const entries = Object.entries(state.revisions).filter(([, entry]) => entry.issue === issue);
    if (entries.some(([, entry]) => entry.status !== 'consumed')) throw new Error('Cannot retire unconsumed work');
    for (const [key] of entries) delete state.revisions[key];
  }
  if (Object.keys(state.revisions).length > MAX_REVISIONS) throw new Error('State capacity reached; retain prior state and reconcile explicitly');
  const wakes = Object.entries(state.revisions).filter(([, entry]) => entry.status === 'pending').map(([key]) => key);
  const dispatchCandidates = wakes.filter(key => state.revisions[key].mode === 'dispatch');
  if (watermark !== null) {
    if (!Number.isFinite(Date.parse(watermark))) throw new Error('Invalid watermark');
    if (state.watermark === null || Date.parse(watermark) > Date.parse(state.watermark)) state.watermark = watermark;
  }
  const delaySeconds = delay(active ? 120 : wakes.length ? 30 : IDLE_SECONDS[Math.min(state.emptyChecks, 5)]);
  state.emptyChecks = wakes.length ? 0 : Math.min(state.emptyChecks + 1, IDLE_SECONDS.length);
  // A newly actionable revision returns the watch to the fast cadence. An unchanged check keeps the count.
  state.quietExpiries = wakes.length ? 0 : state.quietExpiries ?? 0;
  return { state, wakes, dispatchCandidates, delaySeconds, retry: false };
}

// Persist pending, emit bounded output, then persist emitted keys. A crash can repeat output.
export function markEmitted(previous, keys) {
  const state = structuredClone(previous);
  for (const key of keys) {
    if (state.revisions[key]?.status === 'pending') state.revisions[key].status = 'emitted';
  }
  return state;
}

const modeOf = state => state.quietExpiries >= QUIET_EXPIRIES_BEFORE_LONG ? 'long' : 'fast';
/** Record one quiet expiry of the host watch tool (no new relevant revision during its lifetime).
 * Returns the mode: 'fast' restarts the in-session watch; 'long' uses the longer check of LONG_CHECK_SECONDS.
 * The helper starts nothing. The longer check needs a mechanism that the operator authorized for the seat.
 */
export function recordExpiry(previous) {
  const state = structuredClone(previous);
  state.quietExpiries = Math.min((state.quietExpiries ?? 0) + 1, QUIET_EXPIRIES_BEFORE_LONG);
  return { state, mode: modeOf(state) };
}
// A dispatch or an operator message sets the count to 0. reconcile does the same for a newly actionable revision.
export function resetQuietExpiries(previous) {
  const state = structuredClone(previous);
  state.quietExpiries = 0;
  return { state, mode: modeOf(state) };
}

const labelSet = labels => Array.isArray(labels) && labels.every(label => typeof label === 'string')
  ? [...new Set(labels)].sort() : null;
const canonical = value => JSON.stringify(value, (key, item) => item && typeof item === 'object' && !Array.isArray(item)
  ? Object.fromEntries(Object.keys(item).sort().map(name => [name, item[name]])) : item);
const isRecord = value => Boolean(value) && typeof value === 'object' && !Array.isArray(value);

/** Decide if an observed revision is the seat's own write. All seats can post with one account,
 * so the author does not identify the seat. Any doubt returns false, and the watch reports the revision.
 * Comment: change {kind:'comment', id, updatedAt, body}; observed {id, updatedAt, body} must be equal to it.
 * Issue or PR: before and observed are snapshots {labels, ...fields}; change is
 * {kind:'issue', addLabels, removeLabels, set}. The revision is own only if observed is equal to
 * before plus the change. One more difference (a foreign label, body edit or state) returns false.
 */
export function isOwnRevision({ before = null, change, observed } = {}) {
  if (!isRecord(change) || !isRecord(observed)) return false;
  if (change.kind === 'comment') {
    return ['id', 'updatedAt', 'body'].every(name => ['string', 'number'].includes(typeof change[name]) &&
      change[name] === observed[name]) && typeof change.body === 'string' && Number.isFinite(Date.parse(change.updatedAt));
  }
  if (change.kind !== 'issue' || !isRecord(before)) return false;
  const { addLabels = [], removeLabels = [], set = {} } = change;
  const [had, seen, added, removed] = [before.labels, observed.labels, addLabels, removeLabels].map(labelSet);
  if (!had || !seen || !added || !removed || !isRecord(set) || Object.hasOwn(set, 'labels')) return false;
  const { labels: beforeLabels, ...beforeFields } = before;
  const { labels: observedLabels, ...observedFields } = observed;
  const expectedLabels = [...new Set([...had.filter(label => !removed.includes(label)), ...added])].sort();
  return canonical(expectedLabels) === canonical(seen) &&
    canonical({ ...beforeFields, ...set }) === canonical(observedFields);
}
