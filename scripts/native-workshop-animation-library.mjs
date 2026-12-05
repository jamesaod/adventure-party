import fs from 'node:fs/promises';
import path from 'node:path';
import {randomUUID} from 'node:crypto';
import {registerHooks} from 'node:module';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {animationCategory,isTailoredAnimation} from '../js/workshop-animation-browser.mjs';
import {retargetKevinClip} from '../js/kevin-animation-retarget.mjs';
import {retargetHumanoidClip} from '../js/mixamo-retarget.mjs';
import {prepareStudioAnimations} from '../js/studio-animations.mjs';
import {restoreAnimationSkinBindPose} from '../js/repository-fbx-animations.mjs';
import {levelBowDraw} from '../js/level-bow-draw.mjs';
registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
const {FBXLoader}=await import('../assets/vendor/three/addons/loaders/FBXLoader.js');
export async function animationCatalog(repo){
 const result={kevin:[],shared:[],errors:[]};
 try{const m=JSON.parse(await fs.readFile(path.join(repo,'.local/kevin-animations/manifest.json'),'utf8'));result.kevin=m.clips.map(c=>({...c,category:c.masked?'pose':animationCategory(c)}));}catch(e){result.errors.push('Kevin local library: '+e.message);}
 try{const m=JSON.parse(await fs.readFile(path.join(repo,'data/animation-library-sources.json'),'utf8'));result.shared=[...m.animations,{label:'Sword And Shield Run',file:'assets/animations/locomotion/sword-shield-run.fbx',restoreSkinBindPose:true,retargetMode:'anatomical-aim'},{label:'Walking',file:'assets/animations/locomotion/walking-test.fbx',restoreSkinBindPose:true,retargetMode:'anatomical-aim'}];}catch(e){result.errors.push('Shared library: '+e.message);}
 return result;
}
const buffer=b=>b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength);
async function parse(bytes,file){
 if(/\.fbx$/i.test(file)){
  // Source materials are irrelevant to skeleton retargeting. Match the existing
  // headless FBX fixtures without requiring a DOM or decoding embedded pictures.
  const windowBefore=globalThis.window,loadBefore=THREE.TextureLoader.prototype.load,urls=[];
  globalThis.window={URL:{createObjectURL(blob){const url=URL.createObjectURL(blob);urls.push(url);return url;}},innerWidth:1,innerHeight:1};
  THREE.TextureLoader.prototype.load=function(){return new THREE.Texture();};
  try{const scene=new FBXLoader().parse(buffer(bytes),'');return {scene,animations:scene.animations};}
  finally{THREE.TextureLoader.prototype.load=loadBefore;if(windowBefore===undefined)delete globalThis.window;else globalThis.window=windowBefore;for(const url of urls)URL.revokeObjectURL(url);}
 }
 return new GLTFLoader().register(()=>({name:'headless-materials',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(buffer(bytes),'');
}
// Same named, unique bindings as mob-workshop.mjs portable(); UUIDs must not escape.
export function portableAnimation(clip,model){
 const c=clip.clone();for(const t of c.tracks){const dot=t.name.lastIndexOf('.'),key=t.name.slice(0,dot),node=model.getObjectByProperty('uuid',key)||model.getObjectByName(key);if(!node?.name)throw Error('Unsupported animation binding: '+t.name);let count=0;model.traverse(o=>{if(o.name===node.name)count++;});if(count!==1)throw Error('Animation node names must be unique: '+node.name);t.name=node.name+t.name.slice(dot);}return THREE.AnimationClip.toJSON(c);
}
export async function importLibraryAnimations({repo,bytes,draft,source,keys}){
 const catalog=await animationCatalog(repo),entries=source==='kevin'?catalog.kevin:source==='shared'?catalog.shared:null;
 if(!entries)throw Error('Unknown animation library');
 const selected=[...new Set(keys)].map(key=>{const e=entries.find(e=>(source==='kevin'?e.sourceKey:e.file)===key);if(!e)throw Error('Unknown library motion: '+key);return e;});
 if(!selected.length)throw Error('Choose an animation');
 const clips=structuredClone(draft.clips),ids=[],sources=[];let target=null;
 for(const e of selected){
  const old=clips.find(c=>source==='kevin'?c.sourceLibrary==='kevin'&&c.sourceKey===e.sourceKey:c.name===e.label);
  const version=e.retargetVersion||(e.referenceBowTiming?3:2);
  if(old&&(source==='shared'||old.kevinRetargetVersion===version)){ids.push(old.id);continue;}
  target??=await parse(bytes,'model.glb');
  const file=path.resolve(repo,source==='kevin'?'.local/kevin-animations':'',e.file);
  const sourceBytes=await fs.readFile(file),loaded=await parse(sourceBytes,file);sources.push({file,bytes:sourceBytes});
  target.scene.updateMatrixWorld(true);
  let prepared=[];
  if(source==='kevin'){
   const original=loaded.animations.find(c=>c.name===e.name);if(!original)throw Error('Missing Kevin source motion: '+e.name);
   let adapted=retargetKevinClip(THREE,original,loaded.scene,target.scene,{label:e.displayName||`Kevin ${e.pack} ${e.sex} · ${e.name}`,masked:e.masked});
   if(e.referenceBowTiming)adapted=levelBowDraw(THREE,adapted,target.scene,e.referenceBowTiming);
   prepared=[{id:old?.id||randomUUID(),kevinRetargetVersion:version,referenceBowTiming:e.referenceBowTiming?structuredClone(e.referenceBowTiming):undefined,name:adapted.name,duration:adapted.duration,data:portableAnimation(adapted,target.scene),category:e.category,attackType:e.attackType,tailored:isTailoredAnimation(e),tailoredLibrary:isTailoredAnimation(e),derivedFrom:e.derivedFrom?structuredClone(e.derivedFrom):undefined,sourceLibrary:'kevin',sourceKey:e.sourceKey,sourcePack:e.pack,sourceVariant:e.sex,sourceAnimation:e.name,masked:e.masked}];
  }else{
   let hasSkin=false;loaded.scene.traverse(o=>{if(o.isSkinnedMesh)hasSkin=true;});if(e.restoreSkinBindPose&&hasSkin)restoreAnimationSkinBindPose(THREE,loaded.scene);
   prepared=prepareStudioAnimations(loaded.animations||[]).map(c=>{const a=retargetHumanoidClip(THREE,c,loaded.scene,target.scene,e.label||c.name,{mode:e.retargetMode||'world-bind-delta',hipTranslation:'scaled-world-y'});return {id:randomUUID(),name:a.name,duration:a.duration,data:portableAnimation(a,target.scene),sourceLibrary:'shared',...(e.actionProfiles?{actionProfiles:[...e.actionProfiles]}:{})};});
   if(!prepared.length)throw Error(e.file+' has no animations.');
  }
  for(const c of prepared){const i=clips.findIndex(old=>old.id===c.id);if(i<0)clips.push(c);else clips[i]={...clips[i],...c};ids.push(c.id);}
 }
 return {clips,ids,sources};
}

// Export only animation data for an already-built Workshop skeleton. The source
// corrections are the same ones used by build-godot-slice, without model rebuilds.
export async function prepareNativePreviewClip({bytes,draft,id,handPose}){
 const {correctHandClip}=await import('./workshop-hand-animation.mjs');
 const {removeWorkshopRootTravel,isWorkshopLocomotionClip}=await import('../js/workshop-grounding.mjs');
 const source=draft.clips.find(c=>c.id===id);if(!source)throw Error('Missing preview clip');
 const loaded=await parse(bytes,'model.glb'),model=loaded.scene;model.updateMatrixWorld(true);
 const raw=JSON.parse(Buffer.from(bytes).subarray(20,20+Buffer.from(bytes).readUInt32LE(12))),joints=raw.skins[0].joints;
 const parents=new Map();raw.nodes.forEach((n,i)=>(n.children||[]).forEach(c=>parents.set(c,i)));
 const bones=joints.map(i=>({name:raw.nodes[i].name,parent:joints.indexOf(parents.get(i))}));
 const clip=correctHandClip(THREE,model,THREE.AnimationClip.parse(source.data),handPose);
 const targets=[];
 for(const track of clip.tracks){const dot=track.name.lastIndexOf('.'),name=track.name.slice(0,dot),property=track.name.slice(dot+1),matches=[];model.traverse(n=>{if(n.name===name)matches.push(n);});if(matches.length!==1)throw Error('Ambiguous preview binding '+name);targets.push({name,property,bone:!!matches[0].isBone,boneIndex:joints.indexOf(loaded.parser.associations.get(matches[0])?.nodes)});track.name=matches[0].uuid+'.'+property;}
 removeWorkshopRootTravel(clip,model,{locomotion:isWorkshopLocomotionClip(draft,source)});
 const gltf={asset:{version:'2.0'},scene:raw.scene,scenes:raw.scenes,nodes:raw.nodes.map(n=>{const {mesh,...rest}=n;return rest;}),skins:raw.skins.map(s=>{const {inverseBindMatrices,...rest}=s;return rest;}),buffers:[],bufferViews:[],accessors:[],animations:[{name:'preview',channels:[],samplers:[]}]},chunks=[];let size=0;
 const accessor=(values,width)=>{const data=Buffer.from(Float32Array.from(values).buffer),view=gltf.bufferViews.push({buffer:0,byteOffset:size,byteLength:data.length})-1;chunks.push(data);size+=data.length;return gltf.accessors.push({bufferView:view,componentType:5126,count:values.length/width,type:width===1?'SCALAR':width===4?'VEC4':'VEC3',...(width===1?{min:[Math.min(...values)],max:[Math.max(...values)]}:{})})-1;};
 clip.tracks.forEach((t,i)=>{const target=targets[i],node=joints[target.boneIndex];if(node==null)throw Error('Nonbone preview track');const sampler=gltf.animations[0].samplers.push({input:accessor(t.times,1),output:accessor(t.values,target.property==='quaternion'?4:3),interpolation:t.getInterpolation()===THREE.InterpolateDiscrete?'STEP':'LINEAR'})-1;gltf.animations[0].channels.push({sampler,target:{node,path:{position:'translation',quaternion:'rotation',scale:'scale'}[target.property]}});});
 gltf.buffers=[{byteLength:size}];let json=Buffer.from(JSON.stringify(gltf));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);const header=Buffer.alloc(20);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+size,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);const bh=Buffer.alloc(8);bh.writeUInt32LE(size);bh.writeUInt32LE(0x004e4942,4);
 return {id,bones,duration:clip.duration,sourceName:source.name,glb:Buffer.concat([header,json,bh,...chunks]).toString('base64')};
}
