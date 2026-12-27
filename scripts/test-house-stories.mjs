import assert from 'node:assert/strict';
import {Scene,Vector3,Matrix4} from '../assets/vendor/three/three.module.min.js';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
import {parsePack,seedPack} from '../js/exploration-authoring.mjs';
const start=meadow('houses','Houses');
let count=0;
for(const vertical of [true,false])for(const ridge of ['ns','ew'])for(const other of ['ns','ew']){
 for(const a of [1,2,3])for(const b of [1,2,3]){
  let m=timberHome(start,{x:2,z:2},{x:4,z:5},'s',ridge,'slate',a);
  const x=vertical?2:5,z=vertical?6:2;
  m=timberHome(m,{x,z},{x:x+2,z:z+3},'n',other,'teal',b);
  m=parsePack(JSON.stringify(seedPack(m))).maps[0];
  assert.equal(m.doors.length,2);
  const groups=await loadHomes(m);
  for(const {bays,ground} of groups)bays.forEach((bay,i)=>{
   const supports=ground[i].parts.filter(part=>part[7]===7);
   if(bay.inside||!bay.lip)return assert.equal(supports.length,0);
   if(bay.kind==='wall')assert.equal(supports.length,3);
   for(const [,x,y,z,d,length,,profile,angle] of supports){
    const dz=Math.sin(angle)*length/2,dy=Math.cos(angle)*length/2;
    assert(z-dz>0&&z-dz<.09,'foot must enter wall');
    assert(z+dz>.09&&z+dz<1.5*bay.lip,'head must sit under projection');
    assert(y+dy>3.44&&y+dy<3.56,'head must enter sill');
    for(const [tone,u,v,,w,h] of ground[i].parts)
     if(tone===2&&h<.2&&Math.abs(x-u)<(w+d)/2)assert(y-dy-d/2>v+h/2,'clear header');
   }
  });
  for(const {homes,upper} of groups)homes.forEach((h,i)=>{
   const plan=upper[i],stories=h.x===2&&h.z===2?a:b;
   assert.equal(plan.levels.length,stories);
   assert.equal(plan.roof.parts.filter(([tone,,,,,,height])=>tone===8&&height===.15).length,1,'one chimney cap per house');
   assert(Math.abs(plan.roof.ridge-plan.levels[stories-1]-2.025397)<.0001);
   for(const side of plan.sides)assert.equal(side.parts.filter(p=>p[0]===11).length,stories-1);
  });
  const scene=new Scene(),axis=vertical?'z':'x';
  assert.equal(placeHomes(scene,groups,3,3.5),2);
  scene.updateMatrixWorld();
  const roofs=scene.children.filter(o=>o.name==='GenerateHouse roof').sort((a,b)=>a.position[axis]-b.position[axis]);
  const wall=vertical?16.5:13.5,along=vertical?'x':'z';
  for(const [index,roof] of roofs.entries()){
   let extension=0,interior=0;
   const eave=(index?other:ridge)===(vertical?'ew':'ns');
   const higher=index?b>a:a>b;
   const v=new Vector3(),m=new Matrix4();
   for(const mesh of roof.children){
    const pos=mesh.geometry.attributes.position;
    for(let j=0;j<(mesh.isInstancedMesh?mesh.count:1);j++){
     if(mesh.isInstancedMesh){mesh.getMatrixAt(j,m);m.premultiply(mesh.matrixWorld)}
     else m.copy(mesh.matrixWorld);
     for(let k=0;k<pos.count;k++){
      v.fromBufferAttribute(pos,k).applyMatrix4(m);
      if((v[axis]-wall)*(index?-1:1)<=1e-5)continue;
      if(v[along]>4.5+1e-5&&v[along]<(vertical?13.5:16.5)-1e-5){
       assert(eave&&higher,'roof penetrates neighboring wall');
       if(Math.abs(v[along]-(vertical?9:10.5))<1)interior++;
      }
      extension++;
     }
    }
   }
   if(eave)assert(extension>0,'missing corner eave');
   if(eave&&higher)assert(interior>0,'missing middle of elevated eave');
  }
  count++;
 }
}
const legacy=timberHome(start,{x:2,z:2},{x:5,z:6});
delete legacy.timberHomes[0].stories;
assert.equal((await loadHomes(legacy))[0].upper[0].levels.length,3);
console.log('PASS',count,'adjacent story/roof combinations and legacy default');
