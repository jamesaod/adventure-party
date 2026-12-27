import assert from 'node:assert/strict';
import {seedPack,eraseBlocks,parsePack} from '../js/exploration-authoring.mjs';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes} from '../js/house-mesh.mjs';
const house=(m,x)=>timberHome(m,{x,z:3},{x:x+2,z:5});
const pack=seedPack(house(house(meadow('row','Row'),3),6)),m=pack.maps[0];
const p={x:4,z:4};
for(const k of ['landmarks','torches','quarterWalls'])m[k]=[p];
m.encounters=[{cells:[p],spawnX:4,spawnZ:4}];
m.exits=[p];
assert.equal(eraseBlocks(pack,m,{x:5,z:5},{x:3,z:3}),9);
for(const k of ['landmarks','torches','quarterWalls','encounters','exits'])assert.equal(m[k].length,0);
assert.equal(m.edges.length,12);assert.equal(m.doors.length,1);
assert.equal((await loadHomes(m)).length,1);
for(let z=3;z<=5;z++){
 for(const [k,t] of Object.entries({grid:'...',ground:'ggg',environment:'ooo',ceiling:'aaa'}))assert.equal(m[k][z].slice(3,6),t);
 assert.deepEqual(m.ambientLight[z].slice(3,6),[null,null,null]);
}
parsePack(JSON.stringify(pack));
eraseBlocks(pack,m,{x:7,z:4},{x:7,z:4});
assert.equal(m.timberHomes.length,0);
assert.equal(m.ground[4][6],'w');
eraseBlocks(pack,m,{x:0,z:0},{x:15,z:15});
assert.equal(m.edges.length,0);
parsePack(JSON.stringify(pack));
console.log('PASS Erase All, single square, rectangle, adjacent home, full map and save');
