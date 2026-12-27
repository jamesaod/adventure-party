import assert from 'node:assert/strict';
import {Scene} from '../assets/vendor/three/three.module.min.js';
import {resizeMap,parsePack,seedPack} from '../js/exploration-authoring.mjs';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
const original=timberHome(meadow('test','Expansion'),{x:2,z:2},{x:4,z:4});
const expanded=resizeMap(structuredClone(original),64,64,true);
for(const k of ['edges','doors','start','timberHomes'])assert.deepEqual(expanded[k],original[k]);
for(const key of ['grid','environment','ground'])original[key].forEach((row,z)=>assert(expanded[key][z].startsWith(row)));
assert.equal(expanded.environment[63][63],'o');
assert.equal(expanded.ground[63][63],'g');
for(const stories of [1,2,3])for(const ridge of ['ns','ew']){
 const m=timberHome(expanded,{x:60,z:59},{x:63,z:61},'s',ridge,'slate',stories,'cathedral');
 const restored=parsePack(JSON.stringify(seedPack(m))).maps[0];
 assert.equal(restored.width,64);
 assert.equal(restored.height,64);
 assert.equal(restored.timberHomes.at(-1).walls,'cathedral');
 const groups=await loadHomes(restored);
 const g=groups.find(g=>g.homes[0].walls==='cathedral');
 assert.equal(g.bays.filter(b=>b.kind==='door').length,1);
 assert(g.ground.some(p=>p.parts.some(part=>part[9])));
 assert(g.upper[0].roof.faces.length>8);
 const scene=new Scene();
 assert.equal(placeHomes(scene,groups,3,3.5),2);
 scene.traverse(m=>{
  if(m.isMesh)assert(m.geometry.attributes.position.array.every(Number.isFinite));
  if(m.isInstancedMesh)assert(m.instanceMatrix.array.every(Number.isFinite));
 });
}
console.log('PASS 64x64 outdoor expansion, retained house, rectangular window walls, both ridge directions, 1–3 floors and reload');