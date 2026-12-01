import {BASIN_MAX_METRES} from './combat-wet-basins.mjs';
import {createRenderCanvas} from './combat-render-host.mjs';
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
 const waterState=revision&&typeof revision==='object'&&Number.isFinite(revision.level)?revision:null;
 if(waterState)revision=JSON.stringify([waterState.terrain,waterState.level]);
 const key=[kind,poseKey,entity.deathPresentationStartedAt,entity.x,entity.y,bedDepth,factor,revision,...matrix.elements.map(v=>Math.round(v*1e5)/1e5),...root.quaternion.toArray()].join(':');
 if(records.get(entity)?.key===key&&records.get(entity)?.root===root)return false;
 const prior=records.get(entity),geometryKey=[kind,poseKey,entity.deathPresentationStartedAt,entity.x,entity.y,factor,...matrix.elements.map(v=>Math.round(v*1e5)/1e5),...root.quaternion.toArray()].join(':');
 const geometry=prior?.root===root&&prior.geometryKey===geometryKey?prior.geometry:[];
 const reuseGeometry=geometry.length>0;
 // A stream does not rise with basin rainwater. Dry basin vertices stay fixed
 // until their own flood threshold, including geometry spanning both regions.
 const levelOnly=!!(reuseGeometry&&waterState&&prior.waterState&&prior.waterState.terrain===waterState.terrain&&prior.canReuseWaterSamples);
 if(levelOnly&&prior.bedDepth===bedDepth&&Math.max(prior.waterState.level,waterState.level)<=prior.firstFlood){
  prior.key=key;prior.revision=revision;prior.waterState={...waterState};return false;
 }
 let canReuseWaterSamples=levelOnly,firstFlood=levelOnly?prior.firstFlood:Infinity;
 const segments=[],p=new THREE.Vector3(),ground=new THREE.Vector3();
 if(!reuseGeometry){root.updateMatrixWorld(true);
 root.traverseVisible(mesh=>{
  if(!mesh.isMesh||mesh.userData.corpseSnowShell||mesh.userData.embeddedArrow)return;
  const g=mesh.geometry,pos=g?.attributes.position;if(!pos)return;
  const vertices=[];
  for(let i=0;i<pos.count;i++){
   mesh.getVertexPosition(i,p).applyMatrix4(mesh.matrixWorld);
   ground.set(p.x,0,p.z).applyMatrix4(matrix);
   vertices.push({x:ground.x,y:ground.y,height:p.y/factor});
  }
  geometry.push({vertices,index:g.index,n:g.index?g.index.count:pos.count});
 });}
 // Terrain is sampled once per posed geometry/terrain revision. Level-only
 // changes use the exact production basin formula, never a new terrain lookup.
 if(!levelOnly&&(!reuseGeometry||prior.revision!==revision))canReuseWaterSamples=!!waterState;
 for(const part of geometry){
  const vertices=part.vertices;
  if(levelOnly){for(const v of vertices)if(v.basinDepth!==null){const water=Math.max(0,waterState.level-BASIN_MAX_METRES+v.basinDepth);v.surface=water-v.basinDepth;v.wet=water>.0005;}}
  else if(!reuseGeometry||prior.revision!==revision)for(const v of vertices){
   const w=sample(v.x,v.y);v.surface=(w?.water||0)-(w?.depth||0);v.wet=(w?.water||0)>.0005;
   v.basinDepth=w?.basinDepth;
   if(v.basinDepth!==null){if(Number.isFinite(v.basinDepth))firstFlood=Math.min(firstFlood,BASIN_MAX_METRES-v.basinDepth);else canReuseWaterSamples=false;}
  }
  for(const v of vertices)v.h=v.height-bedDepth-v.surface;
  const {index,n}=part;
  for(let i=0;i+2<n;i+=3){
   const a=vertices[index?index.getX(i):i],b=vertices[index?index.getX(i+1):i+1],c=vertices[index?index.getX(i+2):i+2];
   // The common all-above/all-below case needs no edge arrays or hit objects.
   if((a.h<0)===(b.h<0)&&(a.h<0)===(c.h<0))continue;
   let count=0,ax=0,ay=0,bx=0,by=0;
   for(let j=0;j<3;j++){
    const u=j===0?a:j===1?b:c,v=j===0?b:j===1?c:a;
    if((u.h<0)===(v.h<0)||!u.wet&&!v.wet)continue;
    const t=u.h/(u.h-v.h),x=u.x+(v.x-u.x)*t,y=u.y+(v.y-u.y)*t;
    if(count++===0){ax=x;ay=y;}else{bx=x;by=y;}
   }
   if(count===2)segments.push([ax,ay,bx,by]);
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
 records.set(entity,{key,root,kind,segments,revision,waterState:waterState?{...waterState}:null,canReuseWaterSamples,firstFlood,bedDepth,geometryKey,geometry,groundPoint,restedAt:sameRest?prior.restedAt:performance.now(),started:entity.deathPresentationStartedAt,x:entity.x,y:entity.y});return true;
}
export function corpseGroundPoint(entity){
 const r=records.get(entity);
 return entity?.alive===false&&r?.kind==='corpse'&&r.started===entity.deathPresentationStartedAt&&r.x===entity.x&&r.y===entity.y?r.groundPoint:null;
}
export function corpseGroundBlend(entity,now=performance.now()){
 const r=records.get(entity);if(!corpseGroundPoint(entity))return 1;
 const t=Math.max(0,Math.min(1,(now-r.restedAt)/300));return t*t*(3-2*t);
}
export function corpseWaterline(entity){return records.get(entity);}
// A shared world-space distance mask: fixed 4 MiB, rebuilt only on record changes.
export function createCorpseWaterlineMask(createCanvas=createRenderCanvas){
 const canvas=createCanvas(1024,1024);canvas.width=canvas.height=1024;
 const ctx=canvas.getContext('2d'),texture=new THREE.CanvasTexture(canvas);texture.generateMipmaps=false;texture.minFilter=texture.magFilter=THREE.LinearFilter;
 let previous=new Set();
 function update(movers){
  const next=new Set();
  for(const {entity} of movers){
   if(!entity||entity.fled)continue;
   if(entity.alive&&entity.walkPresentation){clearUnitWaterline(entity);continue;}
   const record=records.get(entity);
   if(record?.segments.length&&(entity.alive===false?record.kind==='corpse':standingWaterlineEligible(entity)&&record.kind==='standing'))next.add(record);
  }
  if(next.size===previous.size&&[...next].every(r=>previous.has(r)))return;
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
