import {expect,it} from 'vitest';
import result from './schema-diagnostic-result.json';

// Guards safety: the published result holds no prompt, key or private path.
it('the published diagnostic result has consistent totals and no private field',()=>{
  expect(result.knownCostMicrodollars+result.heldMicrodollars).toBe(result.exposureMicrodollars);
  expect(result.heldMicrodollars-401694).toBe(result.newHeldMicrodollars);
  expect(result.cumulativeCountCalls).toBe(6+result.newCountCalls);
  expect(result.cumulativeTrialSlots).toBe(5+result.newTrialSlots);
  expect(result.observedUsage.inputTokens+result.observedUsage.outputTokens).toBe(result.observedUsage.totalTokens);
  expect(result.resolvedEnvelopeFieldShapes).toEqual([
    {name:'frequency_penalty',type:'number',method:'public-candidate-hash-match'},
    {name:'presence_penalty',type:'number',method:'public-candidate-hash-match'},
    {name:'tool_usage',type:'object',method:'public-candidate-hash-match'}
  ]);
  expect(result.retries).toBe(0);
  expect(result.nativeTransferProof).toBe(false);
  expect(result.productionRecommendation).toBe(false);
  for(const forbidden of ['promptText','responseText','apiKey','privatePath','providerRequestId'])expect(JSON.stringify(result)).not.toContain(forbidden);
});
