import assert from 'node:assert/strict';
import {Scene,Box3} from '../assets/vendor/three/three.module.min.js';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
import {parsePack,seedPack} from '../js/exploration-authoring.mjs';
const draw=(m,x,z,f,r,p)=>timberHome(m,{x,z},{x:x+2,z:z+2},f,r,p);
const start=meadow('row','Row');
const palettes=['terracotta','slate','teal','cobalt'];
for(const ridge of ['ns','ew','auto'])for(const vertical of [true,false]){
 let m=start;
 for(let i=0;i<4;i++)m=draw(m,1+(vertical?0:3*i),1+(vertical?3*i:0),vertical?'s':'e',ridge,palettes[i]);
 m=parsePack(JSON.stringify(seedPack(m))).maps[0];
 assert.deepEqual(m.timberHomes.map(h=>h.palette),palettes);
 assert.equal(m.doors.length,4);
 const groups=await loadHomes(m),bays=groups.flatMap(g=>g.bays);
 assert.equal(bays.length,39);
 assert.equal(bays.filter(b=>b.inside&&b.kind==='wall').length,9);
 for(const {homes,upper} of groups)homes.forEach((h,i)=>h.cuts.forEach((c,j)=>{
  if(c.length)assert.equal(upper[i].sides[j].windows.length,0);
 }));
 const scene=new Scene();
 assert.equal(placeHomes(scene,groups,3,3.5),4);
 const roofs=scene.children.filter(c=>c.name==='GenerateHouse roof');
 const axis=vertical?'z':'x';
 const bounds=roofs.map(r=>new Box3().setFromObject(r)).sort((a,b)=>a.min[axis]-b.min[axis]);
 assert.equal(bounds.length,4);
 for(let i=1;i<4;i++)assert(bounds[i-1].max[axis]<=bounds[i].min[axis]+1e-5);
}
let m=draw(start,5,5,'e');
for(const [x,z] of [[8,5],[2,5],[5,2]])m=draw(m,x,z,'s');
assert.throws(()=>draw(m,5,8,'s'),/only entrance/);
assert.equal(m.doors.length,4);
const partial=draw(draw(start,2,2,'s'),5,4,'n');
assert.equal((await loadHomes(partial)).flatMap(g=>g.bays).filter(b=>b.inside).length,1);
console.log('PASS four palettes, rows, rotated roofs, partial joins, door relocation, enclosure rejection');
