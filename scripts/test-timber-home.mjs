import assert from 'node:assert/strict';
import {blankEdgeMap,seedPack,parsePack} from '../js/exploration-authoring.mjs';
import {timberHome} from '../js/timber-home.mjs';
import {groundKind} from '../js/exploration-ground.mjs';
const m=blankEdgeMap('house','House');
for(const front of ['n','s','e','w']){
 const a={x:3,z:3},b={x:9,z:8};
 const house=timberHome(m,b,a,front);
 for(const ridge of ['ns','ew']){
  const rotated=parsePack(JSON.stringify(seedPack(timberHome(m,b,a,front,ridge)))).maps[0];
  assert.equal(rotated.timberHomes[0].ridge,ridge);
  assert.deepEqual(rotated.edges,house.edges);
 }
 assert.deepEqual(house,timberHome(m,a,b,front));
 const saved=parsePack(JSON.stringify(seedPack(house))).maps[0];
 assert.equal(saved.doors.length,1);
 assert(saved.edges.some(e=>e.kind==='window'));
 assert.equal(groundKind(saved,4,4),'wood');
 assert.equal(saved.ceiling[4][4],'w');
 assert.throws(()=>timberHome(saved,a,b,front),/overlap/);
}
assert.throws(()=>timberHome(m,{x:1,z:1},{x:1,z:4}),/at least/);
assert.throws(()=>timberHome(m,{x:3,z:12},{x:5,z:15}),/approach/);
assert.equal(timberHome(m,{x:2,z:2},{x:3,z:3}).doors.length,1);
assert.deepEqual(m,blankEdgeMap('house','House'));
console.log('PASS timber homes, front directions, reverse drag, open ground floor, protected walls, map bounds and pack reload');
