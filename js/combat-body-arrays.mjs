import {createAnimationArrayPool} from './combat-animation-arrays.mjs';
// Private geometry/BufferAttribute objects retain independent GPU ownership.
// Only immutable prepared body payloads share CPU storage; equipment is excluded.
const pool=createAnimationArrayPool(),records=[];
export function shareBodyGeometryArrays(root,{enabled=true,label='Workshop body'}={}){
 for(let i=records.length-1;i>=0;i--)if(!records[i].root.deref())records.splice(i,1);
 let bytes=0,duplicateBytes=0,arrays=0;const seen=new Set();
 root.traverse(mesh=>{if(!mesh.isMesh||!mesh.geometry||seen.has(mesh.geometry))return;seen.add(mesh.geometry);
  const g=mesh.geometry,attributes=[g.index,...Object.values(g.attributes),...Object.values(g.morphAttributes).flat()].filter(Boolean);
  for(const attribute of attributes){
   // Interleaved/instanced attributes may have independent update semantics.
   if(attribute.isInterleavedBufferAttribute||attribute.isInstancedBufferAttribute||!attribute.array)continue;
   const original=attribute.array,shared=pool.intern(original);bytes+=original.byteLength;arrays++;
   if(shared!==original){duplicateBytes+=original.byteLength;if(enabled)attribute.array=shared;}
  }
 });
 const record={root:new WeakRef(root),label,bytes,duplicateBytes,arrays,shared:enabled};records.push(record);
 return {label,bytes,duplicateBytes,arrays,shared:enabled};
}
export function bodyGeometrySharingSnapshot(){
 for(let i=records.length-1;i>=0;i--)if(!records[i].root.deref())records.splice(i,1);
 return records.map(({root,...record})=>record);
}

// Use before any future feature edits an existing body payload in place.
export function makeBodyGeometryArraysPrivate(geometry){
 for(const attribute of [geometry.index,...Object.values(geometry.attributes),...Object.values(geometry.morphAttributes).flat()].filter(Boolean)){
  if(attribute.isInterleavedBufferAttribute||attribute.isInstancedBufferAttribute)continue;
  attribute.array=attribute.array.slice();attribute.needsUpdate=true;
 }
 return geometry;
}
