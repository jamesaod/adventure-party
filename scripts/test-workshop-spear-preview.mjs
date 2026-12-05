import assert from 'node:assert/strict';
import {spearPreviewHands} from '../js/workshop-spear-preview.mjs';
const e={main:'spear-1',off:'none',shield:'none'};
assert.equal(spearPreviewHands(e,{sourceAnimation:'Attack1H01_R'}),1);
assert.equal(spearPreviewHands(e,{sourceAnimation:'AttackPolearm01'}),2);
assert.equal(spearPreviewHands(e,{name:'Custom'},'one-handed-thrust-move'),1);
assert.equal(spearPreviewHands(e,{sourceAnimation:'AttackPolearm01'},'one-handed-thrust'),1);
assert.equal(spearPreviewHands(e,{sourceAnimation:'Attack1H01_R'},'two-handed-spear'),2);
assert.equal(spearPreviewHands({...e,shield:'shield-orc'},{sourceAnimation:'AttackPolearm01'},'two-handed-spear'),1);
assert.equal(spearPreviewHands({...e,main:'voulge-guisarme-1'},{sourceAnimation:'Attack1H01_R'}),1);
assert.equal(spearPreviewHands(e,null),2);
console.log('PASS spear preview: clip handedness, explicit action slots, occupied off hand, non-spear isolation');

assert.equal(spearPreviewHands({...e,main:'voulge-guisarme-1'},{sourceAnimation:'CombatIdle1H01'},'one-handed-thrust-idle'),1);
assert.equal(spearPreviewHands({...e,main:'voulge-guisarme-1'},{sourceAnimation:'CombatIdlePolearm01'},'polearm-idle'),2);
