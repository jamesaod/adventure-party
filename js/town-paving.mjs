import * as T from '../assets/vendor/three/three.module.min.js';
import shapes from './ircss-paving.mjs';
import {quarterAt} from './quarter-walls.mjs?v=R238C274';
export const pavingCode={'brick-road':'b','stone-courtyard':'k'};
const tones={b:[0xb89876,0xaf8867,0xc1a288,0xa98568],k:[0x99978c,0xb0a996,0xa09d94,0xaaa291]};
export function pieces(map,x,z,emit,eligible=()=>true){
 const kind=map.ground?.[z]?.[x];
 if(!tones[kind])return;
 const brick=kind==='b',cols=brick?7:9,rows=brick?14:10;
 const same=(u,v)=>map.ground[v]?.[u]===kind;
 const vertical=(a,b)=>brick&&(same(a,b-1)||same(a,b+1))&&!same(a-1,b)&&!same(a+1,b);
 const turn=vertical(x,z);
 const joins=step=>{
  const a=x+(turn?0:step),b=z+(turn?step:0);
  return same(a,b)&&vertical(a,b)===turn&&!quarterAt(map,a,b)&&eligible({x:a,z:b});
 };
 const prev=joins(-1),next=joins(1);
 let seed=(x+1)*17389+(z+1)*6397;
 function rand(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
 for(let j=0;j<rows;j++){
  for(let i=-(j%2)*.5;i<cols;i++){
   // The earlier square owns the single stone spanning a shared seam.
   if(i<0&&prev)continue;
   const l=Math.max(0,i),r=next?i+1:Math.min(cols,i+1);
   let u=(l+r)/2/cols-.5,v=(j+.5)/rows-.5;
   const w=(r-l)/cols*(brick?.955:.99),d=(brick?.90:.99)/rows;
   const angle=(rand()-.5)*(brick?.042:.13);
   emit(kind,Math.floor(rand()*shapes[kind].length),turn?-v:u,turn?u:v,w,d,angle+(turn?Math.PI/2:0),tones[kind][Math.floor(rand()*4)],rand());
  }
 }
}
const previews=new Map();
export function pavingPreview(code,map={ground:[code]},x=0,z=0){
 const key=code+x+","+z+JSON.stringify(map.ground.slice(Math.max(0,z-2),z+2).map(r=>r.slice(Math.max(0,x-2),x+2)))+(map.ground[z-1]?.[x]===code||map.ground[z+1]?.[x]===code?'v':'')+(map.ground[z]?.[x-1]===code||map.ground[z]?.[x+1]===code?'h':'');
 if(!previews.has(key)){
  const c=document.createElement('canvas');c.width=c.height=192;
  const ctx=c.getContext('2d');ctx.fillStyle='#564c42';ctx.fillRect(0,0,192,192);
  for(const [dx,dz] of [[0,0],[-1,0],[0,-1]])pieces(map,x+dx,z+dz,(k,i,u,v,w,d,a,color)=>{
   u+=dx;v+=dz;if(u<-.51||v<-.51)return;
   ctx.save();ctx.translate((u+.5)*192,(v+.5)*192);ctx.rotate(a);
   ctx.fillStyle='#'+color.toString(16);ctx.beginPath();ctx.roundRect(-w*96,-d*96,w*192,d*192,k==='b'?2:6);ctx.fill();ctx.restore();
  });
  previews.set(key,c.toDataURL());
 }
 return previews.get(key);
}
export function placePaving(scene,map,cell,visible){
 const batches=new Map();
 for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++){
  if(!tones[map.ground?.[z]?.[x]]||!visible({x,z})||quarterAt(map,x,z))continue;
  pieces(map,x,z,(k,i,u,v,w,d,a,color,h)=>{
   const key=k+i;
   if(!batches.has(key))batches.set(key,{shape:shapes[k][i],items:[]});
   const m=new T.Matrix4().makeRotationY(-a).scale(new T.Vector3(w*cell,.065,d*cell)).setPosition((x+u)*cell,.006+h*.009,(z+v)*cell);
   batches.get(key).items.push([m,color]);
  },visible);
 }
 for(const {shape:[verts,indices],items} of batches.values()){
  const raw=new T.BufferGeometry();raw.setAttribute('position',new T.Float32BufferAttribute(verts,3));raw.setIndex(indices);
  const geometry=raw.toNonIndexed();geometry.computeVertexNormals();
  const mesh=new T.InstancedMesh(geometry,new T.MeshStandardMaterial({roughness:.97}),items.length);
  items.forEach(([m,color],i)=>{mesh.setMatrixAt(i,m);mesh.setColorAt(i,new T.Color(color))});
  mesh.userData.paving=true;mesh.receiveShadow=true;scene.add(mesh);
 }
}
