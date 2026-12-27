import assert from 'node:assert/strict';

import {Scene} from '../assets/vendor/three/three.module.min.js';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {groundFloor} from '../js/house-ground.mjs';
import stones from '../js/ircss-stones.mjs';
assert.equal(stones.length,100);
globalThis.fetch=()=>assert.fail('House generation requested baked geometry');
for(const [w,d] of [[3,3],[5,3],[3,5],[6,6],[8,4],[4,8],[7,5]])for(const front of ['n','e','s','w']){
 const map=timberHome(meadow('test','test'),{x:2,z:2},{x:w+1,z:d+1},front);
 const groups=await loadHomes(map),{ground,bays}=groups[0];
 const {levels,spans,sides}=groups[0].upper[0];
 assert(Math.abs(levels[1]-4.0352)<.0001&&Math.abs(levels[2]-5.6824)<.0001);
 assert.equal(sides.length,4);
 for(const [i,side] of sides.entries()){
  assert(Math.abs(side.offset-(i%2?w:d)-.1443)<.0001);
  assert.equal(side.span,spans[i%2]);
  assert(side.parts.every(p=>p.every(Number.isFinite)));
  const walls=side.parts.filter(p=>p[0]===11);
  assert.equal(walls.length,2);
  walls.forEach((p,j)=>{
   assert.equal(p[4],side.span);
   assert.equal(p[9],0);
   assert(Math.abs(p[2]+p[5]/2-levels[j+1])<1e-6);
  });
  for(const {a,b,low,high,floor} of side.windows){
   assert(a<b&&a>-side.span/2&&b<side.span/2);
   assert(low>levels[floor]&&high<=levels[floor+1]+.08);
  }
 }
 assert.equal(ground.length,2*(w+d));
 assert.deepEqual(ground,groundFloor(bays));
 assert.equal(ground.filter(b=>b.leaf.length).length,1);
 const scene=new Scene(),doors=new Map();
 assert.equal(placeHomes(scene,groups,3,3.5,false,doors,new Set()),1);
 const hinge=doors.get(map.doors[0].id);
 assert.equal(hinge.children.length,11);
 assert.equal(Math.abs(hinge.userData.openAngle),Math.PI/2);
 for(const [i,plan] of ground.entries()){
  const bay=bays[i],door=bay.kind==='door';
  for(const p of [...plan.parts,...plan.leaf])assert(p.every(Number.isFinite));
  if(door){
   assert.equal(plan.leaf.filter(p=>p[7]===3).length,3);
   for(const [,x,y,,width,height] of plan.parts)
    assert(Math.abs(x)-width/2>=bay.width*1.5-1e-5||y-height/2>=3,'Blocked doorway');
  }
  if(bay.kind==='window'){
   const glass=plan.parts.find(p=>p[0]===5);
   assert(Math.abs(glass[2]/(3.5/2.353889)-1.5)<.026);
   assert.equal(plan.parts.filter(p=>p[7]===4&&p[0]===4).length,7);
  }
  for(const [shape,u,y,z,size] of plan.stones){
   assert(stones[shape]&&size>0&&Number.isFinite(z));
   const verts=stones[shape][0];
   for(let j=0;j<verts.length;j+=3){
    const px=u+verts[j]*size,py=y+verts[j+1]*size;
    assert(py>=0&&py<=3.5&&Math.abs(px)<=1.5);
    if(door&&py<3.06)assert(Math.abs(px)>=bay.width*1.5);
   }
  }
 }
}
console.log('PASS 28 layouts, runtime second and third floors, square corners, overhang, runtime geometry, openings, 8 boards, 3 rails, window profiles, stone clearance');
