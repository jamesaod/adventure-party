import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createExplorationState,act} from '../js/exploration-core.mjs';
import {restoreDiscovery,revealDiscovery,hasSight} from '../js/exploration-discovery.mjs';
import {gateSites} from '../js/gatehouse.mjs';
import {loadHomes} from '../js/house-mesh.mjs';
const map=JSON.parse(fs.readFileSync(new URL('../data/exploration/alderwick.json',import.meta.url)));
const state=createExplorationState(map);
assert.equal(gateSites(map).length,3);
assert.equal((await loadHomes(map)).flatMap(g=>g.upper).length,68);
const discovery=restoreDiscovery(map,null);
function compare(s){
 revealDiscovery(map,s,discovery);
 for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++)
  assert.equal(discovery.visible.has(x+','+z),hasSight(map,s,x,z));
}
for(let i=0;i<7;i++)assert(act(map,state,'forward').moved);
assert.equal(state.z,54);
assert(!act(map,state,'forward').moved);
compare(state);
assert(act(map,state,'door').open);
compare(state);
for(let i=0;i<17;i++)assert(act(map,state,'forward').moved);
assert.equal(state.z,37);
compare(state);
for(const [x,z] of [[31,30],[50,35],[10,21]])compare({...state,x,z});
console.log('PASS Alderwick: 68 houses, 3 gates, south approach to market, exact visibility at six stops');
