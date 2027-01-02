import {expect,it} from 'vitest';
import result from './schema-probe-result.json';

// Guards safety: the published result holds no prompt, key or private path.
it('the published probe result has consistent totals and no private field',()=>{
  expect(result.knownCostMicrodollars+result.heldMicrodollars).toBe(result.exposureMicrodollars);
  expect(result.newCountCalls).toBe(1);
  expect(result.newTrialSlots).toBe(1);
  expect(result.retries).toBe(0);
  expect(result.nativeTransferProof).toBe(false);
  expect(result.productionRecommendation).toBe(false);
  const publicFields=JSON.stringify(result);
  for(const forbidden of ['promptText','responseText','apiKey','privatePath','providerRequestId'])expect(publicFields).not.toContain(forbidden);
});
