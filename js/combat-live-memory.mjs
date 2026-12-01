import {bodyGeometrySharingSnapshot} from './combat-body-arrays.mjs';
import {shadowGeometryFor} from './combat-shadow-geometry.mjs';
// On-demand payload inventory. Weak references must not prolong asset lifetimes.
const roots=new Map();
export function registerLiveAppearance(root,{label,clips=[]}={}){
 let entry=roots.get(root.uuid);
 if(!entry){entry={root:new WeakRef(root),label:label||root.name||root.uuid,clips:[]};roots.set(root.uuid,entry);}
 if(label)entry.label=label;
 if(clips.length)entry.clips=clips.map(clip=>new WeakRef(clip));
}
function inventory(root,clips){
 const buffers=new Set(),images=new Map(),textures=new Map(),geometry=new Set(),materials=new Set(),skeletons=new Set();
 const categories={geometry:new Set(),animation:new Set(),skeleton:new Set()};
 const array=(a,kind)=>{if(ArrayBuffer.isView(a)){buffers.add(a.buffer);categories[kind].add(a.buffer);}};
 const geom=g=>{if(!g||geometry.has(g))return;geometry.add(g);array(g.index?.array,'geometry');for(const a of Object.values(g.attributes||{}))array(a.array||a.data?.array,'geometry');for(const list of Object.values(g.morphAttributes||{}))for(const a of list)array(a.array||a.data?.array,'geometry');};
 root.traverse(o=>{
  geom(o.geometry);if(o.geometry)geom(shadowGeometryFor(o.geometry));
  if(o.skeleton&&!skeletons.has(o.skeleton)){skeletons.add(o.skeleton);array(o.skeleton.boneMatrices,'skeleton');}
  for(const m of [o.material].flat().filter(Boolean)){materials.add(m);for(const t of Object.values(m))if(t?.isTexture){
   let size=0;for(const image of [t.image].flat().filter(Boolean)){const bytes=image.data?.byteLength??((image.width||0)*(image.height||0)*4);images.set(image,bytes);size+=bytes;}
   textures.set(t,size*(t.generateMipmaps?4/3:1));
  }}
 });
 for(const clip of clips)for(const track of clip.tracks){array(track.times,'animation');array(track.values,'animation');}
 return {buffers,images,textures,geometry,materials,skeletons,categories};
}
const sum=values=>[...values].reduce((a,b)=>a+b,0);
function summarize(v){return {geometryBytes:sum([...v.categories.geometry].map(b=>b.byteLength)),animationBytes:sum([...v.categories.animation].map(b=>b.byteLength)),skeletonBytes:sum([...v.categories.skeleton].map(b=>b.byteLength)),decodedImageBytes:sum(v.images.values()),textureStorageEstimate:sum(v.textures.values()),geometries:v.geometry.size,materials:v.materials.size,textures:v.textures.size,skeletons:v.skeletons.size};}
export function snapshotLiveAppearanceMemory(){
 const rows=[],all={buffers:new Set(),images:new Map(),textures:new Map(),geometry:new Set(),materials:new Set(),skeletons:new Set(),categories:{geometry:new Set(),animation:new Set(),skeleton:new Set()}};
 for(const [id,entry] of roots){const root=entry.root.deref();if(!root){roots.delete(id);continue;}const v=inventory(root,entry.clips.map(r=>r.deref()).filter(Boolean));rows.push({id,label:entry.label,...summarize(v)});
 for(const key of ['buffers','geometry','materials','skeletons'])for(const value of v[key])all[key].add(value);
 for(const key of ['images','textures'])for(const [k,value] of v[key])all[key].set(k,value);
 for(const key of Object.keys(all.categories))for(const value of v.categories[key])all.categories[key].add(value);
 }
 return {bodyGeometrySharing:bodyGeometrySharingSnapshot(),appearances:rows,unique:summarize(all),note:'Payload estimates, not heap/VRAM measurements. Texture estimate counts texture objects, RGBA image bytes and generated mipmaps; driver sharing/compression is unknown. Excludes render targets, source cache, JS object overhead and unregistered assets. Rows overlap where resources are shared; unique totals deduplicate identities.'};
}

// Workshop-only on-demand audit. Renderer properties identify actual allocations;
// an absent handle means not uploaded in this renderer, not an unused asset.
export function snapshotWorkshopTextureUsage(renderer){
 const handles=new Map(),textures=new Set(),sources=new Set(),rows=[];
 for(const entry of roots.values()){
  const root=entry.root.deref();if(!root||!entry.clips.length)continue;
  const seen=new Set();root.traverse(mesh=>{for(const material of [mesh.material].flat().filter(Boolean)){
   if(seen.has(material))continue;seen.add(material);
   for(const [slot,texture] of Object.entries(material))if(texture?.isTexture){
    textures.add(texture);sources.add(texture.source);
    const handle=renderer?.properties?.get(texture)?.__webglTexture;
    if(handle&&!handles.has(handle))handles.set(handle,handles.size+1);
    rows.push({appearance:entry.label,mesh:mesh.name,material:material.name,type:material.type,slot,texture:texture.uuid,source:texture.source.uuid,gpuAllocation:handle?handles.get(handle):null,width:texture.image?.width,height:texture.image?.height,colorSpace:texture.colorSpace,channel:texture.channel,wrapS:texture.wrapS,wrapT:texture.wrapT,minFilter:texture.minFilter,magFilter:texture.magFilter,anisotropy:texture.anisotropy,mipmaps:texture.generateMipmaps,roughness:material.roughness,metalness:material.metalness,normalScale:material.normalScale?.toArray(),emissiveIntensity:material.emissiveIntensity});
   }
  }});
 }
 return {textureObjects:textures.size,sources:sources.size,uploadedGpuAllocations:handles.size,rows};
}
