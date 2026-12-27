import {blockingEdgeSegments,edgeLineBlocked,doorKey,edgeCells} from './exploration-edges.mjs?v=R238C274';
import {cellKey} from './exploration-core.mjs?v=R238C274';

export const discoveryKey = map => `adventure-party:explored:${map.id}:${JSON.stringify([map.version,map.grid,map.doors,map.edges])}`;
const opaque = (map,state,x,z) => !map.grid[z]?.[x] || map.grid[z][x]==='#' || (map.grid[z][x]==='D'&&!state.openDoors.has(cellKey(x,z)));

// Supercover grid ray: see the first blocking cell, never through it or a corner.
// Bucket the current door-state segments by the squares they touch.
 // Include both sides of every seam and all four cells at a corner.
function sightIndex(map,state){
 const bins=new Array(map.width*map.height);
 for(const segment of blockingEdgeSegments(map,state.openDoors,'los')){
  const {a,b}=segment;
  const left=Math.max(0,Math.ceil(Math.min(a.x,b.x)-.500001));
  const top=Math.max(0,Math.ceil(Math.min(a.z,b.z)-.500001));
  const right=Math.min(map.width-1,Math.max(a.x,b.x)+.500001);
  const bottom=Math.min(map.height-1,Math.max(a.z,b.z)+.500001);
  for(let z=top;z<=bottom;z++)for(let x=left;x<=right;x++)(bins[z*map.width+x]??=[]).push(segment);
 }
 return bins;
}
export function hasSight(map,state,tx,tz,bins=null) {
  if(!bins&&map.version===2&&edgeLineBlocked(map,state.openDoors,state,{x:tx,z:tz},'los'))return false;
  let x=state.x,z=state.z;
  const dx=tx-x,dz=tz-z,nx=Math.abs(dx),nz=Math.abs(dz),sx=Math.sign(dx),sz=Math.sign(dz);
  const target={x:tx,z:tz};
  let ix=0,iz=0;
  while(ix<nx||iz<nz){
    const local=bins?.[z*map.width+x];
    if(local&&edgeLineBlocked(map,state.openDoors,state,target,'los',local))return false;
    const cross=(1+2*ix)*nz-(1+2*iz)*nx;
    if(cross===0){
      if(opaque(map,state,x+sx,z)||opaque(map,state,x,z+sz))return false;
      x+=sx;z+=sz;ix++;iz++;
    }else if(cross<0){x+=sx;ix++;}else{z+=sz;iz++;}
    if(x===tx&&z===tz){
      const last=bins?.[z*map.width+x];
      return !last||!edgeLineBlocked(map,state.openDoors,state,target,'los',last);
    }
    if(opaque(map,state,x,z))return false;
  }
  return true;
}

export function restoreDiscovery(map,raw) {
  const result={discovered:new Set(),visible:new Set(),knownDoors:new Map()};
  try{
    const saved=JSON.parse(raw);
    if(saved?.version!==1||!Array.isArray(saved.cells))return result;
    for(const key of saved.cells){
      if(typeof key!=='string'||!/^\d+,\d+$/.test(key))continue;
      const [x,z]=key.split(',').map(Number);
      if(x<map.width&&z<map.height)result.discovered.add(cellKey(x,z));
    }
    for(const d of map.doors){const key=doorKey(d);if((map.version===2?edgeCells(map.edges.find(e=>e.id===d.id)).some(p=>result.discovered.has(cellKey(p.x,p.z))):result.discovered.has(key))&&typeof saved.doors?.[key]==='boolean')result.knownDoors.set(key,saved.doors[key]);}
  }catch{/* Missing or malformed browser saves start with blank parchment. */}
  return result;
}

export function revealDiscovery(map,state,discovery) {
  discovery.visible.clear();
  const bins=map.version===2&&map.edges.length>100?sightIndex(map,state):null;
  for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++){
    if(hasSight(map,state,x,z,bins)){const key=cellKey(x,z);discovery.visible.add(key);discovery.discovered.add(key);}
  }
  for(const d of map.doors){const key=doorKey(d);if(map.version===2?edgeCells(map.edges.find(e=>e.id===d.id)).some(p=>discovery.visible.has(cellKey(p.x,p.z))):discovery.visible.has(key))discovery.knownDoors.set(key,state.openDoors.has(key));}
  return discovery;
}

export function saveDiscovery(discovery) {
  return JSON.stringify({version:1,cells:[...discovery.discovered],doors:Object.fromEntries(discovery.knownDoors)});
}
