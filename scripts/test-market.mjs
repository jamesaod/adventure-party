import assert from 'node:assert/strict';
import {Scene,Matrix4,Box3} from '../assets/vendor/three/three.module.min.js';
import {placeMarket} from '../js/alderwick-market.mjs';
import {act,createExplorationState} from '../js/exploration-core.mjs';
import map from '../data/exploration/alderwick.json' with {type:'json'};
const market=placeMarket(new Scene(),map,3),list=market.userData.merchants;
assert.equal(list.length,12);
assert.equal(new Set(list.map(m=>m.trade)).size,7);
assert.deepEqual(list,placeMarket(new Scene(),map,3).userData.merchants);
const squares=new Set(list.map(m=>m.x+','+m.z));
let items=0;
for(const mesh of market.children.filter(o=>o.isInstancedMesh)){
 mesh.geometry.computeBoundingBox();
 for(let i=0;i<mesh.count;i++){
  const matrix=new Matrix4();mesh.getMatrixAt(i,matrix);
  const box=new Box3().copy(mesh.geometry.boundingBox).applyMatrix4(matrix);
  for(const p of [box.min,box.max])assert(squares.has(Math.round(p.x/3)+','+Math.round(p.z/3)),mesh.name);
  items++;
 }
}
const queue=[[32,37]],seen=new Set(['32,37']);
const state=createExplorationState(map);
for(const [x,z] of queue)for(let facing=0;facing<4;facing++){
 const next={...state,x,z,facing};
 if(!act(map,next,'forward').moved||next.x<26||next.x>37||next.z<26||next.z>37)continue;
 const key=next.x+','+next.z;
 assert(!squares.has(key));
 if(!seen.has(key)){seen.add(key);queue.push([next.x,next.z])}
}
for(const {x,z} of list)assert(seen.has((x+(x<32?1:-1))+','+z));
for(let i=26;i<=37;i++)for(const key of ['32,'+i,i+',31',i+',34'])assert(seen.has(key),key);
console.log(items,'items, all 12 displays reachable, clear aisles,',seen.size,'open squares');

