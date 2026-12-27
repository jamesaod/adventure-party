import {WALL_MATERIAL_IDS} from './city-materials.mjs';
import {validateWallFaces} from './wall-surfaces.mjs?v=R238C274';
import {quarterAt,quarterSides,quarterSegments,validateQuarterWalls} from './quarter-walls.mjs?v=R238C274';
// Canonical shared edges: h(x,z) is the north edge of cell x,z;
// v(x,z) is its west edge. Coordinates are independent of any renderer.
export const edgeKey=e=>`${e.axis}:${e.x},${e.z}`;
export const doorKey=d=>d.id||`${d.x},${d.z}`;
export function edgeAtSide(x,z,side){return side==='n'?{axis:'h',x,z}:side==='s'?{axis:'h',x,z:z+1}:side==='e'?{axis:'v',x:x+1,z}:{axis:'v',x,z};}
export function edgeBetween(a,b){return edgeAtSide(a.x,a.z,b.x>a.x?'e':b.x<a.x?'w':b.z>a.z?'s':'n');}
export function edgeCells(e){return e.axis==='h'?[{x:e.x,z:e.z-1},{x:e.x,z:e.z}]:[{x:e.x-1,z:e.z},{x:e.x,z:e.z}];}
export function edgeGeometry(e){
 const a=e.axis==='h'?{x:e.x-.5,z:e.z-.5}:{x:e.x-.5,z:e.z-.5};
 const b=e.axis==='h'?{x:a.x+1,z:a.z}:{x:a.x,z:a.z+1};
 return {a,b,center:{x:(a.x+b.x)/2,z:(a.z+b.z)/2},axis:e.axis==='h'?'z':'x'};
}
const floor=(map,p)=>map.grid[p.z]?.[p.x]==='.';
const edgeCache=new WeakMap(),segmentCache=new WeakMap();
export function effectiveEdges(map){
 const cached=edgeCache.get(map);if(cached?.grid===map.grid&&cached.edges===map.edges&&cached.quarters===map.quarterWalls)return cached.value;
 const all=new Map();
 for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++)if(floor(map,{x,z}))for(const side of ['n','e','s','w']){
  const q=quarterAt(map,x,z);if(q&&quarterSides(q).includes(side))continue;
  const e=edgeAtSide(x,z,side);if(edgeCells(e).some(p=>!floor(map,p)))all.set(edgeKey(e),{...e,id:edgeKey(e),kind:'wall',material:'stone',boundary:true});
 }
 for(const e of map.edges||[])all.set(edgeKey(e),e);
 const value=[...all.values()];edgeCache.set(map,{grid:map.grid,edges:map.edges,quarters:map.quarterWalls,value});return value;
}
export function normalizeDoorWidths(map){
 if(map.version!==2)return map;
 if(![2,3,4,5].includes(map.doorWidthVersion))map.edges=(map.edges||[]).map(e=>e.kind==='door'?{...e,width:(e.width??.84)/2}:e);
 // Update the former standard opening; keep deliberately authored wide gates.
 if(![3,4,5].includes(map.doorWidthVersion))map.edges=(map.edges||[]).map(e=>e.kind==='door'&&[.42,.5].some(w=>Math.abs((e.width??.42)-w)<1e-8)?{...e,width:.375}:e);
 if(map.doorWidthVersion===4)map.edges=(map.edges||[]).map(e=>e.kind==='door'&&Math.abs((e.width??.5625)-.5625)<1e-8?{...e,width:.375}:e);
 map.doorWidthVersion=5;
 return map;
}

export function syncEdgeDoors(map){
 if(map.version!==2)return map;
 map.doors=(map.edges||[]).filter(e=>e.kind==='door').map(e=>{const g=edgeGeometry(e);return {...g.center,id:e.id||edgeKey(e),edgeId:edgeKey(e),axis:g.axis,faceMaterials:e.faceMaterials,material:e.material||'stone',width:e.width??.375,hinge:e.hinge||'start',initialOpen:!!e.initialOpen};});return map;
}
export function upgradeEdgeMap(input){
 const map=structuredClone(input);if(map.version===2)return syncEdgeDoors(normalizeDoorWidths(map));
 const oldDoors=map.doors||[];map.version=2;map.doorWidthVersion=5;map.grid=map.grid.map(row=>row.replaceAll('D','.'));map.edges=[];
 map.migrationNotes=oldDoors.map(d=>`Door ${d.x+1},${d.z+1} moved to its ${d.axis==='z'?'north':'west'} edge; former door square remains floor. Review its placement.`);
 for(const d of oldDoors)map.edges.push({axis:d.axis==='z'?'h':'v',x:d.x,z:d.z,id:`${d.x},${d.z}`,kind:'door',material:'stone',width:.375,hinge:'start',initialOpen:false});
 return syncEdgeDoors(map);
}
export function validateEdges(map){
 validateQuarterWalls(map);
 if(!Array.isArray(map.edges)||map.edges.length>2*map.width*map.height+map.width+map.height)throw Error('Invalid edge list.');
 const keys=new Set(),ids=new Set();
 for(const e of map.edges){
  validateWallFaces(e);
  if(!['h','v'].includes(e.axis)||!Number.isInteger(e.x)||!Number.isInteger(e.z)||e.x<0||e.z<0||e.x>(e.axis==='h'?map.width-1:map.width)||e.z>(e.axis==='h'?map.height:map.height-1))throw Error('Wall edge lies outside the map.');
  const key=edgeKey(e);

  if(keys.has(key)||typeof e.id!=='string'||!e.id||!/^[a-zA-Z0-9_:,.-]{1,120}$/.test(e.id)||ids.has(e.id))throw Error('Duplicate or missing wall edge identity.');keys.add(key);ids.add(e.id);
  if(!['wall','door','window'].includes(e.kind)||!WALL_MATERIAL_IDS.includes(e.material||'stone'))throw Error('Invalid wall edge type or material.');
  const cells=edgeCells(e);if(!cells.some(p=>floor(map,p)))throw Error('Place wall edges beside floor.');
  if(e.kind!=='wall'){
   if(!cells.every(p=>floor(map,p)))throw Error('Doors and windows need floor on both sides.');
   if(!Number.isFinite(e.width)||e.width<(e.kind==='door'?.2:.4)||e.width>1)throw Error('Opening width must be 20–100% for doors or 40–100% for windows.');
   if(e.hinge!==undefined&&!['start','end'].includes(e.hinge))throw Error('Invalid door hinge.');
   if(e.initialOpen!==undefined&&typeof e.initialOpen!=='boolean')throw Error('Invalid initial door state.');
  }
 }
 // The serialized door list is a derived index; edges are authoritative.

}
export function paintEdge(map,edge,kind,settings={}){
 if(map.version!==2)throw Error('Convert this map to edge walls first.');
 if(kind==='erase'&&edgeCells(edge).some(p=>!floor(map,p))&&!(map.edges||[]).some(e=>edgeKey(e)===edgeKey(edge)))throw Error('This boundary encloses void. Paint floor on its other side first.');
 const key=edgeKey(edge),old=(map.edges||[]).find(e=>edgeKey(e)===key),next=structuredClone(map);
 next.edges=next.edges.filter(e=>edgeKey(e)!==key);
 if(kind!=='erase')next.edges.push({...edge,id:old?.id||key,kind,material:settings.material||old?.material||'stone',...((settings.faceMaterials||old?.faceMaterials)?{faceMaterials:{...(settings.faceMaterials||old.faceMaterials)}}:{}),...(kind!=='wall'?{width:settings.width??Math.max(kind==='door'?.2:.4,old?.width??(kind==='door'?.375:.84)),hinge:settings.hinge||old?.hinge||'start',initialOpen:settings.initialOpen??old?.initialOpen??false}:{})});
 syncEdgeDoors(next);validateEdges(next);map.edges=next.edges;map.doors=next.doors;
}
export function blockingEdgeSegments(map,opened,mode='movement'){
 const edges=effectiveEdges(map),key=mode+':'+[...opened].sort().join('|');let cache=segmentCache.get(map);if(cache?.edges!==edges){cache={edges,values:new Map()};segmentCache.set(map,cache);}if(cache.values.has(key))return cache.values.get(key);
 const result=quarterSegments(map).map(s=>({...s,edge:{id:s.id,kind:'wall',material:s.quarter.material,curve:true}}));
 for(const edge of edges){
  const g=edgeGeometry(edge),canPass=edge.kind==='door'&&opened.has(edge.id)||edge.kind==='window'&&(['los','light'].includes(mode)||edge.broken&&mode==='projectile');
  const intervals=canPass?[[0,(1-edge.width)/2],[(1+edge.width)/2,1]]:[[0,1]];
  for(const [a,b] of intervals)if(b-a>1e-7)result.push({edge,a:{x:g.a.x+(g.b.x-g.a.x)*a,z:g.a.z+(g.b.z-g.a.z)*a},b:{x:g.a.x+(g.b.x-g.a.x)*b,z:g.a.z+(g.b.z-g.a.z)*b}});
 }
 if(cache.values.size>16)cache.values.clear();cache.values.set(key,result);return result;
}
export function edgeLineBlocked(map,opened,a,b,mode='movement',segments=blockingEdgeSegments(map,opened,mode)){
 const cross=(u,v)=>u.x*v.z-u.z*v.x,delta=(u,v)=>({x:v.x-u.x,z:v.z-u.z});
 return segments.some(s=>{
  const r=delta(a,b),v=delta(s.a,s.b),q=delta(a,s.a),den=cross(r,v);
  if(Math.abs(den)<1e-9){if(Math.abs(cross(q,r))>1e-9)return false;const length=r.x*r.x+r.z*r.z;if(!length)return false;const t=p=>((p.x-a.x)*r.x+(p.z-a.z)*r.z)/length;return Math.max(Math.min(t(s.a),t(s.b)),0)<Math.min(Math.max(t(s.a),t(s.b)),1);}
  const t=cross(q,v)/den,u=cross(q,r)/den;return t>1e-7&&t<1-1e-7&&u>=-1e-7&&u<=1+1e-7;
 });
}

// Keep addresses on the editing grid. Geometry and tactical segments share
// the same inset, expressed in fractions of one three-metre square.
export function houseInsets(homes=[]){
 const offsets=new Map(),edges=new Map(),fronts=new Map();
 if(!Array.isArray(homes))homes=[];
 homes=homes.filter(h=>h&&[h.x,h.z,h.width,h.depth].every(Number.isInteger)&&h.width>0&&h.depth>0&&h.width<=128&&h.depth<=128);
 for(const h of homes){
  const {x,z,width:w,depth:d}=h;
  for(const side of 'senw'){
   const across=side==='s'||side==='n';
   for(let i=0;i<(across?w:d);i++){
    const e=edgeAtSide(x+(across?i:side==='e'?w-1:0),z+(!across?i:side==='s'?d-1:0),side);
    const key=edgeKey(e);
    if(!edges.has(key))edges.set(key,[]);
    edges.get(key).push({h,side});
    if(h.front===side)fronts.set(key,h);
   }
  }
 }
 const blocked=new Set();
 for(const [key,h] of fronts)if(edges.get(key).length>1)blocked.add(h);
 for(const h of homes){
  const n=blocked.has(h)||![15,30,45,60,90].includes(h.setbackCm)?0:h.setbackCm/300;
  const dx=h.front==='w'?n:h.front==='e'?-n:0;
  const dz=h.front==='n'?n:h.front==='s'?-n:0;
  const sx=1-Math.abs(dx)/h.width,sz=1-Math.abs(dz)/h.depth;
  offsets.set(h,{sx,sz,tx:(h.x+(h.width-1)/2)*(1-sx)+dx/2,tz:(h.z+(h.depth-1)/2)*(1-sz)+dz/2});
 }
 const segments=new Map();
 for(const [key,owners] of edges){
  if(owners.length===1){segments.set(key,offsets.get(owners[0].h));continue}
  // Shared walls span both interiors. Trim only the ends exposed to the street.
  const [axis,coords]=key.split(':'),[x,z]=coords.split(',').map(Number);
  const horizontal=axis==='h',start=(horizontal?x:z)-.5;
  const ends=owners.map(({h})=>{
   const {sx,sz,tx,tz}=offsets.get(h),s=horizontal?sx:sz,t=horizontal?tx:tz;
   return [s*start+t,s*(start+1)+t];
  });
  const lo=Math.min(...ends.map(e=>e[0])),hi=Math.max(...ends.map(e=>e[1]));
  const scale=hi-lo,shift=lo-scale*start;
  segments.set(key,horizontal?{sx:scale,sz:1,tx:shift,tz:0}:{sx:1,sz:scale,tx:0,tz:shift});
 }
 return {offsets,segments};
}
