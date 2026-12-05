import * as THREE from '../assets/vendor/three/three.module.min.js';
import {combatPerformance as perf} from './combat-performance.mjs';

// Presentation-only, renderer-owned cache. Never owns source geometry or animation state.
export function createOutlineAttachmentBatch({maxEntries=8,maxBytes=2*1024*1024,maxParts=16}={}){
 const entries=new Map(),deforming=new WeakSet(),hidden=new THREE.MeshBasicMaterial({visible:false});let bytes=0;
 const release=e=>{e.geometry.dispose();e.material.dispose();bytes-=e.bytes;};
 const clear=()=>{for(const e of entries.values())release(e);entries.clear();};
 function collect(root,camera){
  const meshes=[],parts=[];let unsupported=false;
  root.traverseVisible(mesh=>{
   if((mesh.isLine||mesh.isPoints||mesh.isSprite)&&mesh.layers.test(camera.layers))unsupported=true;
   if(!mesh.isMesh||!mesh.layers.test(camera.layers))return;meshes.push(mesh);
   const g=mesh.geometry,p=g?.attributes.position,m=mesh.material;
   if(mesh.isSkinnedMesh||mesh.isInstancedMesh||mesh.isBatchedMesh||mesh.morphTargetInfluences?.length||Array.isArray(m)||!m?.visible||!p||p.isInterleavedBufferAttribute||p.usage===THREE.DynamicDrawUsage||deforming.has(p))return;
   const count=g.index?.count??p.count,start=Math.max(0,g.drawRange.start),end=Math.min(count,start+g.drawRange.count);
   if(end<=start||start%3||end%3)return;
   parts.push({mesh,geometry:g,position:p,index:g.index,start,end,version:p.version,indexVersion:g.index?.version,count:p.count});
  });return {meshes,parts,unsupported};
 }
 const same=(a,b)=>a.length===b.length&&a.every((x,i)=>{const y=b[i];return x.mesh===y.mesh&&x.geometry===y.geometry&&x.position===y.position&&x.index===y.index&&x.start===y.start&&x.end===y.end&&x.count===y.count&&x.indexVersion===y.indexVersion;});
 function build(parts){
  let vertices=0,indices=0;for(const p of parts){p.offset=vertices;vertices+=p.count;indices+=p.end-p.start;}
  const size=vertices*16+indices*4+parts.length*64;if(size>maxBytes)return null;
  const positions=new Float32Array(vertices*3),ids=new Float32Array(vertices),index=new Uint32Array(indices);let at=0;
  for(let j=0;j<parts.length;j++){const p=parts[j];ids.fill(j,p.offset,p.offset+p.count);for(let i=0;i<p.count;i++){const k=(p.offset+i)*3;positions[k]=p.position.getX(i);positions[k+1]=p.position.getY(i);positions[k+2]=p.position.getZ(i);}for(let i=p.start;i<p.end;i++)index[at++]=p.offset+(p.index?p.index.getX(i):i);}
  const geometry=new THREE.BufferGeometry();geometry.setAttribute('position',new THREE.BufferAttribute(positions,3));geometry.setAttribute('attachmentId',new THREE.BufferAttribute(ids,1));geometry.setIndex(new THREE.BufferAttribute(index,1));
  const matrices=parts.map(()=>new THREE.Matrix4()),material=new THREE.ShaderMaterial({side:THREE.DoubleSide,depthTest:true,depthWrite:true,toneMapped:false,uniforms:{attachmentModelView:{value:matrices}},vertexShader:'attribute float attachmentId;uniform mat4 attachmentModelView['+parts.length+'];void main(){gl_Position=projectionMatrix*attachmentModelView[int(attachmentId)]*vec4(position,1.);}',fragmentShader:'void main(){gl_FragColor=vec4(1.);}'});
  const mesh=new THREE.Mesh(geometry,material);mesh.frustumCulled=false;return {parts,geometry,material,mesh,matrices,bytes:size};
 }
 return {
  draw(renderer,scene,camera,root,mask,{transformsReady=false}={}){
   const {meshes,parts,unsupported}=collect(root,camera);if(unsupported)return false;let entry=entries.get(root);
   // Changing attributes are not repacked in the frame loop. They permanently
   // leave this cache until their source attribute is replaced.
   if(entry){let changed=false;for(const p of entry.parts)if(p.position.version!==p.version){deforming.add(p.position);changed=true;}if(changed){release(entry);entries.delete(root);perf.count('outlineAttachmentDynamicFallbacks');return false;}}
   if(parts.length<2||parts.length>maxParts){if(entry){release(entry);entries.delete(root);}return false;}
   if(entry&&!same(entry.parts,parts)){release(entry);entries.delete(root);entry=null;}
   if(!entry){entry=build(parts);if(!entry)return false;while(entries.size>=maxEntries||bytes+entry.bytes>maxBytes){const key=entries.keys().next().value;release(entries.get(key));entries.delete(key);}entries.set(root,entry);bytes+=entry.bytes;perf.count('outlineAttachmentBuilds');}
   else {entries.delete(root);entries.set(root,entry);perf.count('outlineAttachmentHits');}
   if(!transformsReady){scene.updateMatrixWorld();camera.updateMatrixWorld();}for(let i=0;i<entry.parts.length;i++)entry.matrices[i].multiplyMatrices(camera.matrixWorldInverse,entry.parts[i].mesh.matrixWorld);
   const originals=meshes.map(mesh=>[mesh,mesh.material]),override=scene.overrideMaterial;
   try{
    for(const [mesh,material] of originals)mesh.material=entry.parts.some(p=>p.mesh===mesh)?hidden:Array.isArray(material)?material.map(m=>m?.visible?mask:hidden):material?.visible?mask:hidden;
    scene.overrideMaterial=null;entry.mesh.layers.mask=camera.layers.mask;scene.add(entry.mesh);renderer.render(scene,camera);perf.count('outlineAttachmentPartsCombined',entry.parts.length);perf.count('outlineAttachmentDrawsSaved',entry.parts.length-1);return true;
   }finally{scene.remove(entry.mesh);scene.overrideMaterial=override;for(const [mesh,material] of originals)mesh.material=material;}
  },
  clear,diagnostics:()=>({entries:entries.size,bytes,maxBytes}),dispose(){clear();hidden.dispose();}
 };
}
