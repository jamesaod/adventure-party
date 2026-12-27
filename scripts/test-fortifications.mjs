import assert from 'node:assert/strict';
import {Scene} from '../assets/vendor/three/three.module.min.js';
import {fortify,parsePack,seedPack,eraseBlocks,resizeMap} from '../js/exploration-authoring.mjs';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {terrainForEncounter} from '../js/exploration-encounters.mjs';
import {placeForts} from '../js/fortifications.mjs';
import {walkable} from '../js/exploration-core.mjs';
const a={x:10,z:7},b={x:13,z:7},c={x:13,z:11};
const start=meadow('fort','Fort');
assert.throws(()=>fortify(start,a,c,'rampart'));
assert.throws(()=>fortify(start,start.start,start.start,'tower'));
assert.throws(()=>fortify(timberHome(start,a,{x:12,z:9}),a,a,'tower'));
// An explicitly painted stone border must not block the first two squares.
for(const x of [0,15])for(const z of [0,15]){
 const corner={x,z},near={x:x?14:1,z},original=structuredClone(start);
 for(const p of [corner,near]){
  const edgeZ=z?16:0;
  original.edges.push({axis:'h',x:p.x,z:edgeZ,id:'h:'+p.x+','+edgeZ,kind:'wall',material:'stone',faceMaterials:{a:'stone',b:'stone'}});
 }
 const edgeX=x?16:0;
 original.edges.push({axis:'v',x:edgeX,z,id:'v:'+edgeX+','+z,kind:'wall',material:'stone'});
 const placed=fortify(original,corner,corner,'tower');
 assert.equal(placed.edges.length,1);
 const joined=fortify(placed,near,corner,'rampart');
 assert.equal(joined.edges.length,0);
 assert.equal(joined.forts[x+','+z],'tower');
 assert.equal(joined.forts[near.x+','+z],'rampart');
 parsePack(JSON.stringify(seedPack(joined)));
 assert.equal(original.edges.length,3);
 original.edges[0].faceMaterials.a='red-brick';
 assert.throws(()=>fortify(original,near,corner,'rampart'));
 assert.equal(original.edges.length,3);
}
let m=fortify(start,b,a,'rampart');
m=fortify(m,b,c,'rampart');
m=fortify(m,a,a,'tower');
m=fortify(m,a,b,'rampart');
const pack=parsePack(JSON.stringify(seedPack(m)));
m=pack.maps[0];
assert.equal(m.forts['10,7'],'tower');
assert.throws(()=>resizeMap(m,12,16));
for(const cut of [false,true]){
 const scene=new Scene(),backing=new Set();
 assert.equal(placeForts(scene,m,3,backing,cut),8);
 assert(scene.children.some(o=>o.geometry.type==='CylinderGeometry'));
 for(const mesh of scene.children)assert(mesh.instanceMatrix.array.every(Number.isFinite));
 assert(backing.has('edge-v:10,7'));
}
const battle=()=>terrainForEncounter(m,{x:9,z:7},new Set(),64,31.5,1);
const t=battle();
for(let i=1;i<=4;i++){
 assert(!walkable(m,{},9+i,7));
 assert(!t.walkableHex(i,0));
}
assert(t.walls.some(w=>w.id==='edge-v:10,7'&&w.blocksLOS&&w.blocksMovement));
eraseBlocks(pack,m,a,b);
assert(!m.forts['10,7']&&m.forts['13,8']);
assert(battle().walkableHex(1,0));
parsePack(JSON.stringify(pack));
console.log('PASS fort joins, placement guards, cutaway, save, movement, combat, sight and erasure');

