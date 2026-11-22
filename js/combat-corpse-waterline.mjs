import * as THREE from '../assets/vendor/three/three.module.min.js';
const records=new WeakMap();
export function standingWaterlineEligible(entity){return !!entity?.alive&&!entity.fled&&!entity.walkPresentation;}
// Cached actual mesh intersections, shared by settled bodies and stationary legs.
// Walking discards its record so stopping always samples the new standing pose.
export function clearUnitWaterline(entity){return entity?records.delete(entity):false;}
export function cacheStandingWaterline(root,entity,matrix,factor,bedDepth,sample,revision,poseKey='held'){
 if(!standingWaterlineEligible(entity))return clearUnitWaterline(entity);
 return cacheWaterline(root,entity,matrix,factor,bedDepth,sample,revision,'standing',poseKey);
}
export function cacheCorpseWaterline(root,entity,matrix,factor,bedDepth,sample,revision){
 if(!entity||entity.alive!==false)return false;
 return cacheWaterline(root,entity,matrix,factor,bedDepth,sample,revision,'corpse','settled');
}
function cacheWaterline(root,entity,matrix,factor,bedDepth,sample,revision,kind,poseKey){
 const key=[kind,poseKey,entity.deathPresentationStartedAt,entity.x,entity.y,bedDepth,factor,revision,...matrix.elements.map(v=>Math.round(v*1e5)/1e5),...root.quaternion.toArray()].join(':');
 if(records.get(entity)?.key===key&&records.get(entity)?.root===root)return false;
 const prior=records.get(entity),geometryKey=[kind,poseKey,entity.deathPresentationStartedAt,entity.x,entity.y,bedDepth,factor,...matrix.elements.map(v=>Math.round(v*1e5)/1e5),...root.quaternion.toArray()].join(':');
 const geometry=prior?.root===root&&prior.geometryKey===geometryKey?prior.geometry:[];
 const reuseGeometry=geometry.length>0;
 const segments=[],p=new THREE.Vector3(),ground=new THREE.Vector3();
 if(!reuseGeometry){root.updateMatrixWorld(true);
 root.traverseVisible(mesh=>{
  if(!mesh.isMesh||mesh.userData.corpseSnowShell)return;
  const g=mesh.geometry,pos=g?.attributes.position;if(!pos)return;
  const vertices=[];
  for(let i=0;i<pos.count;i++){
   mesh.getVertexPosition(i,p).applyMatrix4(mesh.matrixWorld);
   ground.set(p.x,0,p.z).applyMatrix4(matrix);
   vertices.push({x:ground.x,y:ground.y,height:p.y/factor-bedDepth});
  }
  geometry.push({vertices,index:g.index,n:g.index?g.index.count:pos.count});
 });}
 for(const part of geometry){
  const vertices=part.vertices.map(v=>{const w=sample(v.x,v.y);return {x:v.x,y:v.y,h:v.height-((w?.water||0)-(w?.depth||0)),wet:(w?.water||0)>.0005};});
  const {index,n}=part;
  for(let i=0;i+2<n;i+=3){
   const v=[0,1,2].map(j=>vertices[index?index.getX(i+j):i+j]),hits=[];
   for(let j=0;j<3;j++){const a=v[j],b=v[(j+1)%3];if((a.h<0)===(b.h<0)||!a.wet&&!b.wet)continue;const t=a.h/(a.h-b.h);hits.push([a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t]);}
   if(hits.length===2)segments.push([...hits[0],...hits[1]]);
  }
 }
 // The standing anchor can remain on a bank while the prone body falls into
 // the channel. Retain its actual resting footprint center, independent of
 // subsequent camera changes and terrain tilt (which must not feed back).
 const sameRest=prior?.root===root&&prior.started===entity.deathPresentationStartedAt&&prior.x===entity.x&&prior.y===entity.y;
 let groundPoint=sameRest?prior.groundPoint:null;
 if(kind==='corpse'&&!groundPoint){
  let minX=Infinity,minY=Infinity,maxX=-Infinity,maxY=-Infinity;
  for(const part of geometry)for(const v of part.vertices){minX=Math.min(minX,v.x);minY=Math.min(minY,v.y);maxX=Math.max(maxX,v.x);maxY=Math.max(maxY,v.y);}
  if(Number.isFinite(minX))groundPoint={x:(minX+maxX)/2,y:(minY+maxY)/2};
 }
 records.set(entity,{key,root,kind,segments,geometryKey,geometry,groundPoint,started:entity.deathPresentationStartedAt,x:entity.x,y:entity.y});return true;
}
export function corpseGroundPoint(entity){
 const r=records.get(entity);
 return entity?.alive===false&&r?.kind==='corpse'&&r.started===entity.deathPresentationStartedAt&&r.x===entity.x&&r.y===entity.y?r.groundPoint:null;
}
export function corpseWaterline(entity){return records.get(entity);}
// A shared world-space distance mask: fixed 4 MiB, rebuilt only on record changes.
export function createCorpseWaterlineMask(){
 const canvas=document.createElement('canvas');canvas.width=canvas.height=1024;
 const ctx=canvas.getContext('2d'),texture=new THREE.CanvasTexture(canvas);texture.generateMipmaps=false;texture.minFilter=texture.magFilter=THREE.LinearFilter;
 let previous=[];
 function update(movers){
  const next=[];
  for(const {entity} of movers){
   if(!entity||entity.fled)continue;
   if(entity.alive&&entity.walkPresentation){clearUnitWaterline(entity);continue;}
   const record=records.get(entity);
   if(record&&(entity.alive===false?record.kind==='corpse':standingWaterlineEligible(entity)&&record.kind==='standing'))next.push(record);
  }
  if(next.length===previous.length&&next.every((r,i)=>r===previous[i]))return;
  previous=next;ctx.fillStyle='white';ctx.fillRect(0,0,1024,1024);
  const path=new Path2D(),scale=1024/128,unit=128/3;
  for(const r of next)for(const [ax,ay,bx,by]of r.segments){path.moveTo((ax/unit+64)*scale,(64-ay/unit/.568329)*scale);path.lineTo((bx/unit+64)*scale,(64-by/unit/.568329)*scale);}
  ctx.lineCap='round';ctx.lineJoin='round';
  for(let i=12;i>=1;i--){const distance=i*.015;ctx.strokeStyle='rgb('+Array(3).fill(Math.round(distance/.25*255)).join(',')+')';ctx.lineWidth=distance*2*scale;ctx.stroke(path);}
  texture.needsUpdate=true;
 }
 ctx.fillStyle='white';ctx.fillRect(0,0,1024,1024);texture.needsUpdate=true;
 return {texture,update,dispose:()=>texture.dispose()};
}
