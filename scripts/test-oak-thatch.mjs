import assert from 'node:assert/strict';
import {Scene} from '../assets/vendor/three/three.module.min.js';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
import {parsePack,seedPack} from '../js/exploration-authoring.mjs';
for(const ridge of ['ns','ew'])for(const stories of [1,2,3]){
 for(const roof of ['straw','reed','aged','straight','curved']){
  let map=timberHome(meadow('test','Oak'),{x:2,z:2},{x:4,z:3},'s',ridge,'slate',stories,'oak',roof);
  map=timberHome(map,{x:5,z:2},{x:7,z:3},'s',ridge,'slate',2,'stone','reed');
  const groups=await loadHomes(parsePack(JSON.stringify(seedPack(map))).maps[0]);
  const {homes,ground,bays,upper}=groups[0];
  assert.equal(homes[0].walls,'oak');
  assert.equal(homes[0].roofType,roof);
  assert(ground.every((g,i)=>!bays[i].oak||!g.stones.length));
  assert(ground.some(g=>g.leaf.length));
  assert.equal(upper[0].roof.mantle?.hip,({straw:0,reed:.48,aged:1})[roof]);
  const scene=new Scene();
  assert.equal(placeHomes(scene,groups,3,3.5),2);
  scene.traverse(m=>{
   if(m.isMesh)assert(m.geometry.attributes.position.array.every(Number.isFinite));
   if(m.isInstancedMesh)assert(m.instanceMatrix.array.every(Number.isFinite));
  });
 }
}
console.log('PASS 30 oak and adjoining stone pairs, save/load, roof shapes, openings, finite meshes');
