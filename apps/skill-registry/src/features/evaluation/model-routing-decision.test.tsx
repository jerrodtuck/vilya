import {renderToStaticMarkup} from 'react-dom/server';
import {describe,expect,it} from 'vitest';
import {ModelRoutingDecision} from './model-routing-decision';
import evidence from './model-routing-evidence.json';

describe('model routing decision',()=>{
  it('shows the accounted exposure of the evidence file',()=>{
    const html=renderToStaticMarkup(<ModelRoutingDecision/>);
    const exposure='$'+evidence.localProbe.accountedExposureUsd.toFixed(2)+' total accounted exposure';
    expect(html).toContain(exposure);
  });
});
