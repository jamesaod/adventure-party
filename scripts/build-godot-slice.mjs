import {populateReactionDefaults} from './native-reaction-defaults.mjs';
import {REACTION_SLOTS} from '../js/reaction-animation-slots.mjs';
import {nativeLoadoutDrafts} from './native-loadouts.mjs';
import {correctHandClip} from './workshop-hand-animation.mjs';
import fs from 'node:fs';
import {ITEM_CATALOG} from '../js/item-catalog.mjs';
import {savedFit} from '../js/mob-workshop-fit-store.mjs';
import {autoEquipBestShield} from '../js/auto-shield.mjs';
import path from 'node:path';
import crypto from 'node:crypto';
import {pathToFileURL,fileURLToPath} from 'node:url';
import {registerHooks} from 'node:module';
import {nativeCombatDefinition} from './godot-combat-bridge.mjs';
import {resolveAssignment} from '../js/mob-workshop-core.mjs';
import {prepareEquipment} from './godot-equipment-bridge.mjs';
export const DEFAULT_NATIVE_UNITS=[
 {id:'wood-elf-archer',packagePath:'data/mobs/wood-elf-archer.workshop-unit.json'},
 {id:'orc-warrior',packagePath:'data/mobs/orc-warrior.workshop-unit.json'},
 {id:'orc-warrior-flail',packagePath:'data/mobs/orc-warrior.workshop-unit.json',main:'flail',nameSuffix:' — Flail'}
];
export async function buildNativeUnits({repo=path.join(path.dirname(fileURLToPath(import.meta.url)),'..'),out,units=DEFAULT_NATIVE_UNITS,preview=false}={}){
repo=path.resolve(repo);out=path.resolve(out||path.join(repo,'native/godot/generated'));
if(new Set(units.map(u=>u.id)).size!==units.length)throw Error('Duplicate native unit ID');
for(const unit of units)if(!/^[a-z0-9][a-z0-9-]{1,79}$/.test(unit.id))throw Error('Invalid native unit ID');
const load=p=>import(pathToFileURL(path.join(repo,p)));
const THREE=await load('assets/vendor/three/three.module.min.js');
registerHooks({resolve(s,c,next){return s==='three'?{url:pathToFileURL(path.join(repo,'assets/vendor/three/three.module.min.js')).href,shortCircuit:true}:next(s,c);}});
const {GLTFLoader}=await load('assets/vendor/three/addons/loaders/GLTFLoader.js');
const {removeWorkshopRootTravel,isWorkshopLocomotionClip}=await load('js/workshop-grounding.mjs');
fs.mkdirSync(out,{recursive:true});
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
const manifest={schema:3,build:'G062',engine:'4.7.2',sourceBuild:'R238C502',units:[],limitations:['Source-weighted prepared loadouts and owned weapon switching; broader unit/action families remain gated.']};
manifest.bridgeSourceHashes=Object.fromEntries(['scripts/godot-combat-bridge.mjs','scripts/godot-equipment-bridge.mjs','js/auto-shield.mjs','js/mob-workshop-fit-store.mjs','js/studio-shield.mjs','js/workshop-animation-runtime.mjs','js/mob-workshop-core.mjs','js/workshop-grounding.mjs','js/workshop-action-slots.mjs','js/humanoid-rig.mjs','assets/vendor/three/addons/loaders/GLTFLoader.js','assets/vendor/three/three.module.min.js'].map(p=>[p,hash(fs.readFileSync(path.join(repo,p)))]));
for(const spec of units){
 const id=spec.id,packagePath=spec.packagePath||null;
 const raw=spec.pack?Buffer.from(JSON.stringify(spec.pack)):fs.readFileSync(path.resolve(repo,packagePath));
 const pack=JSON.parse(raw);
 if(spec.main){pack.draft.equipment.main=spec.main;pack.draft.equipment.grips.main=savedFit(pack.draft,'main');pack.name+=spec.nameSuffix||'';}
 const input=spec.modelBytes?Buffer.from(spec.modelBytes):fs.readFileSync(path.join(repo,pack.model.file));
 if(hash(input)!==pack.model.sha256)throw Error('Source hash mismatch');
 if(input.length<28||input.toString('ascii',0,4)!=='glTF'||input.readUInt32LE(4)!==2)throw Error('Native Workshop conversion currently requires GLB 2; preserve FBX source for a future adapter');
 if(!preview)await populateReactionDefaults({repo,bytes:input,draft:pack.draft});
 const jsonLength=input.readUInt32LE(12),gltf=JSON.parse(input.subarray(20,20+jsonLength));
 const binHeader=20+jsonLength,original=input.subarray(binHeader+8,binHeader+8+input.readUInt32LE(binHeader));
 const chunks=[original];let length=original.length;
 // Use the production loader's exact node-name disambiguation and joint hierarchy.
 const loaded=await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(input.buffer.slice(input.byteOffset,input.byteOffset+input.byteLength),'');
 const model=loaded.scene,nodes=new Array(gltf.nodes.length);
 model.traverse(o=>{const association=loaded.parser.associations.get(o);if(association?.nodes!=null)nodes[association.nodes]=o;});model.updateMatrixWorld(true);
 const names=new Map();nodes.forEach((n,i)=>{names.set(n.name,names.has(n.name)?null:i);});
 function accessor(values,size){const floats=Float32Array.from(values);if([...floats].some(n=>!Number.isFinite(n)))throw Error('Nonfinite animation');const data=Buffer.from(floats.buffer);const view=gltf.bufferViews.push({buffer:0,byteOffset:length,byteLength:data.length})-1;chunks.push(data);length+=data.length;const a={bufferView:view,componentType:5126,count:values.length/size,type:size===1?'SCALAR':size===3?'VEC3':'VEC4'};if(size===1){a.min=[Math.min(...values)];a.max=[Math.max(...values)];}return gltf.accessors.push(a)-1;}
 const bindBounds=new THREE.Box3().setFromObject(model,true);
 if(preview&&!pack.draft.clips.length){
  const bone=nodes.find(n=>n?.isBone);if(!bone)throw Error('Native actor preview requires a rigged model; original bytes are saved');
  const clip=new THREE.AnimationClip('Rest pose',1,[new THREE.QuaternionKeyframeTrack(bone.name+'.quaternion',[0,1],[...bone.quaternion.toArray(),...bone.quaternion.toArray()])]);
  pack.draft.clips.push({id:'native-rest-preview',name:clip.name,duration:1,data:THREE.AnimationClip.toJSON(clip)});
 }

 const equipment=await prepareEquipment({repo,out,THREE,GLTFLoader,model,draft:pack.draft,bindBounds});
 let combat;
 try{combat=nativeCombatDefinition(pack.draft,equipment.descriptors);}catch(error){
  if(!preview)throw error;
  combat={weapon:{item:pack.draft.equipment.main||'none'},actionSlots:{idle:'idle',move:'move',attack:'one-handed-swing'},inventory:[],ranged:null};
 }
 const variants={};
 variants[combat.weapon.item]={combat,equipment:equipment.descriptors,actions:{idle:'idle',move:'move'}};
 const liveVariants=[];
 for(const row of (preview?[]:combat.inventory)){
  const item=ITEM_CATALOG[row.catalogItemId];
  if(row.qty<=0||!row.equippable||item?.category!=='weapon'||item.id===combat.weapon.item)continue;
  const draft=structuredClone(pack.draft);draft.equipment.main=item.appearance?.studioId;
  if(!draft.equipment.main||!savedFit(draft,'main'))throw Error('Missing saved alternate weapon fit '+row.name);
  draft.equipment.grips.main=savedFit(draft,'main');
  const candidate=nativeCombatDefinition(draft,[{slot:'main',item:draft.equipment.main}]);
  const shield=autoEquipBestShield({inventory:candidate.inventory,classes:draft.classes});
  if(shield)draft.equipment.shield=ITEM_CATALOG[shield.catalogItemId].appearance.studioId;
  const prepared=await prepareEquipment({repo,out,THREE,GLTFLoader,model,draft,bindBounds});
  const variantCombat=nativeCombatDefinition(draft,prepared.descriptors);
  variants[item.id]={combat:variantCombat,equipment:prepared.descriptors,actions:{idle:item.id+'-idle',move:item.id+'-move'}};
  liveVariants.push(prepared);variants[item.id].references={};variants[item.id].equipmentReferences={};
 }
 gltf.animations=[];const assignments={},references={},equipmentReferences={};
 const requests=new Map([...new Set(['idle','move','one-handed-swing','bow','death',combat.actionSlots.attack])].map(slot=>[slot,slot==='idle'||slot==='move'?combat.actionSlots[slot]:slot]));
 for(const variant of Object.values(variants)){
  for(const slot of ['idle','move'])requests.set(variant.actions[slot],variant.combat.actionSlots[slot]);
  requests.set(variant.combat.actionSlots.attack,variant.combat.actionSlots.attack);
 }
 const reactionVariants={};
 for(const [slot] of REACTION_SLOTS){
  const list=pack.draft.assignments[slot]||[];
  reactionVariants[slot]=list.map((assignment,i)=>{const key=i?slot+'__variant_'+i:slot;requests.set(key,assignment);return key;});
 }
 const deathVariants=resolveAssignment(pack.draft,'death').assignments.map((assignment,i)=>{
  const key='death__variant_'+i;requests.set(key,assignment);return key;
 });
 if(!deathVariants.length)deathVariants.push('death'); // Incomplete Workshop previews use the existing rest/clip fallback.
 if(preview){
  for(const [slot,list] of Object.entries(pack.draft.assignments))list.forEach((a,i)=>requests.set(i?slot+'__variant_'+i:slot,a));
  pack.draft.clips.forEach((clip,i)=>requests.set('clip__'+i,{clipId:clip.id,start:0,end:clip.duration,speed:1,loop:false}));
  for(const [slot,value] of requests)if(typeof value==='string'&&!resolveAssignment(pack.draft,value).assignments.length){
   const clip=pack.draft.clips[0];if(!clip)throw Error('Assign or import an animation before building preview');
   requests.set(slot,{clipId:clip.id,start:0,end:clip.duration,speed:1,loop:false});
  }
 }
 const preparedClips=new Map();
 for(const [slot,requested] of requests){
  const assignment=typeof requested==='object'?requested:resolveAssignment(pack.draft,requested).assignments[0];if(!assignment)throw Error('Missing native action '+requested);
  const source=pack.draft.clips.find(c=>c.id===assignment.clipId);if(!source)throw Error('Missing assigned clip');
  let prepared=preparedClips.get(source.id);
  if(!prepared){
  const clip=correctHandClip(THREE,model,THREE.AnimationClip.parse(source.data),pack.draft.equipment.primaryHandPose);const targets=[];
  for(const t of clip.tracks){const dot=t.name.lastIndexOf('.'),name=t.name.slice(0,dot),property=t.name.slice(dot+1),index=names.get(name);if(index==null)throw Error('Unbound or ambiguous '+name);targets.push({index,property});t.name=nodes[index].uuid+'.'+property;}
  removeWorkshopRootTravel(clip,model,{locomotion:isWorkshopLocomotionClip(pack.draft,source)});
  const animation={name:slot,samplers:[],channels:[]};
  clip.tracks.forEach((t,i)=>{const {index,property}=targets[i],dest={position:'translation',quaternion:'rotation',scale:'scale'}[property];if(!dest)throw Error('Unsupported track '+property);const interpolation=t.getInterpolation();if(![THREE.InterpolateLinear,THREE.InterpolateDiscrete].includes(interpolation))throw Error('Unsupported interpolation');const sampler=animation.samplers.push({input:accessor(t.times,1),output:accessor(t.values,property==='quaternion'?4:3),interpolation:interpolation===THREE.InterpolateDiscrete?'STEP':'LINEAR'})-1;animation.channels.push({sampler,target:{node:index,path:dest}});});
  prepared={clip,animation};preparedClips.set(source.id,prepared);
  }
  const {clip}=prepared;
  gltf.animations.push({...prepared.animation,name:slot});assignments[slot]={...assignment,sourceName:source.name,duration:clip.duration};
  const mixer=new THREE.AnimationMixer(model);mixer.clipAction(clip).play();
  await equipment.bakeFlail?.(mixer,assignment,slot);
  for(const prepared of liveVariants)await prepared.bakeFlail?.(mixer,assignment,slot);
  mixer.setTime(assignment.start+(slot==='idle'||slot.endsWith('-idle')||assignment.mode==='pose'?0:(assignment.end-assignment.start)*0.45));model.updateMatrixWorld(true);
  references[slot]=nodes.filter(n=>n.isBone&&/CC_Base_(Hip|Head|L_Hand|R_Hand|L_Foot|R_Foot)$/.test(n.name)).map(n=>({name:n.name,position:n.getWorldPosition(new THREE.Vector3()).toArray()}));equipmentReferences[slot]=equipment.references();
  for(let i=0;i<liveVariants.length;i++){
   const variant=Object.values(variants)[i+1];variant.references[slot]=references[slot];variant.equipmentReferences[slot]=liveVariants[i].references();
  }
  if(slot==='bow'&&assignment.bowTiming){mixer.setTime(assignment.bowTiming.release-0.0001);model.updateMatrixWorld(true);equipment.captureProjectileSocket();}if(references[slot].length!==6)throw Error('Expected six pose landmarks');mixer.stopAllAction();mixer.uncacheRoot(model);model.updateMatrixWorld(true);
 }
 gltf.buffers=[{byteLength:length}];gltf.asset.generator='Elemental Plane Engine / Godot Workshop bridge G062';
 let json=Buffer.from(JSON.stringify(gltf));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);const bin=Buffer.concat(chunks);const header=Buffer.alloc(20);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+bin.length,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);const bh=Buffer.alloc(8);bh.writeUInt32LE(bin.length);bh.writeUInt32LE(0x004e4942,4);const result=Buffer.concat([header,json,bh,bin]);fs.writeFileSync(path.join(out,id+'.glb'),result);
 manifest.units.push({id,combat,weaponVariants:variants,name:pack.name,modelAppearance:pack.draft.modelAppearance,height:pack.draft.height,movement:pack.draft.stats.move,reactionVariants,modelUpAxis:pack.draft.modelUpAxis||'Y',source:pack.model,deathVariants,packagePath,packageSha256:hash(raw),generatedSha256:hash(result),assignments,references,equipment:equipment.descriptors,equipmentReferences,bindBounds:{min:bindBounds.min.toArray(),size:bindBounds.getSize(new THREE.Vector3()).toArray()},sourceEquipment:pack.draft.equipment,triangles:gltf.meshes.reduce((sum,m)=>sum+m.primitives.reduce((n,p)=>n+gltf.accessors[p.indices??p.attributes.POSITION].count/3,0),0)});
 equipment.dispose();for(const prepared of liveVariants)prepared.dispose();
 if(!preview&&!spec.main){
  const parent=manifest.units.at(-1);parent.loadouts=[];
  for(const option of nativeLoadoutDrafts(pack.draft)){
   const childId=id+'-loadout-'+option.index,childPack={...pack,id:childId,draft:option.draft};
   const built=await buildNativeUnits({repo,out,units:[{id:childId,pack:childPack,modelBytes:input}]});
   parent.loadouts.push({label:option.label,weight:option.weight,definition:built.units[0]});
  }
 }
 console.log(id, result.length, 'bytes;',gltf.animations.length,'current assigned clips');
}
fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');



return manifest;
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url))await buildNativeUnits({repo:process.argv[2]});
