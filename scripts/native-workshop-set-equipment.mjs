import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {registerHooks} from 'node:module';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {STUDIO_WEAPONS,STUDIO_OFF_HAND_WEAPONS} from '../js/studio-equipment.mjs';
import {STUDIO_SHIELDS,normalizeShield} from '../js/studio-shield.mjs';
import {savedFit,saveFit} from '../js/mob-workshop-fit-store.mjs';
import {baselineFit,applyHandCalibration} from './native-workshop-fits.mjs';
import {prepareEquipment} from './godot-equipment-bridge.mjs';
import {correctHandClip} from './workshop-hand-animation.mjs';
import {removeWorkshopRootTravel,isWorkshopLocomotionClip} from '../js/workshop-grounding.mjs';
export function setWeaponCatalog(){return [...STUDIO_WEAPONS.filter(x=>x.label.startsWith('1.0 ')).map(x=>({id:x.id,label:x.label,kind:'weapon',hands:x.handsRequired||1,left:x.attachmentHand==='left',off:STUDIO_OFF_HAND_WEAPONS.some(o=>o.id===x.id)})),...STUDIO_SHIELDS.filter(x=>x.label.startsWith('1.0 ')).map(x=>({id:x.id,label:x.label,kind:'shield',hands:1,off:false}))];}
export async function prepareSetEquipment({repo,directory,bytes,draft,selection,setId,previewAssignment=null}){
 const catalog=setWeaponCatalog(),copy=structuredClone(draft);
 // Saved units can carry older items that aren't offered as new library drops.
 const inherited=draft.equipment.main;
 if(inherited===selection.main&&!catalog.some(x=>x.id===inherited)){
  const weapon=STUDIO_WEAPONS.find(x=>x.id===inherited);
  if(weapon)catalog.push({id:weapon.id,kind:'weapon',hands:weapon.handsRequired||1,left:weapon.attachmentHand==='left',off:false});
 }
 // Seed existing per-item fits before changing the slot mirrors.
 for(const slot of ['main','off','shield','back'])savedFit(copy,slot);
 for(const slot of ['main','off','shield']){
  const id=selection[slot]||'none',item=catalog.find(x=>x.id===id);
  if(id!=='none'&&(!item||(slot==='shield'?item.kind!=='shield':item.kind!=='weapon')||(slot==='off'&&!item.off)))throw Error('Unsupported '+slot+' item');
  copy.equipment[slot]=id;
 }
 const main=catalog.find(x=>x.id===copy.equipment.main);
 if(main&&(main.hands===2||main.left)&&(copy.equipment.off!=='none'||copy.equipment.shield!=='none'))throw Error('This weapon occupies the other hand');
 if(copy.equipment.off!=='none'&&copy.equipment.shield!=='none')throw Error('Choose an off-hand weapon or shield');
 for(const slot of ['main','off','shield']){
  if(copy.equipment[slot]==='none'){delete copy.equipment.grips[slot];continue;}
  const fit=savedFit(copy,slot)||(slot==='shield'?normalizeShield({leftHandShield:copy.equipment[slot]}):applyHandCalibration(THREE,await baselineFit(copy,bytes,slot),copy.equipment.handCalibrations?.[slot]));
  saveFit(copy,slot,fit);
 }
 const hash=createHash('sha256').update(bytes).update(JSON.stringify({equipment:copy.equipment,height:copy.height,setId,tuning:copy.flailPhysics?.tuning,debug:!!copy._flailDebug,previewAssignment,assignments:copy.assignments,clips:copy.clips.map(c=>[c.id,c.data])})).digest('hex');
 const out=path.join(directory,'set-equipment',hash);await fs.mkdir(out,{recursive:true});
 registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
 const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
 const model=(await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'')).scene;
 model.updateMatrixWorld(true);
 const prepared=await prepareEquipment({repo,out,THREE,GLTFLoader,model,draft:copy,bindBounds:new THREE.Box3().setFromObject(model,true)});
 if(copy.equipment.main==='flail'||copy.equipment.off==='flail'){
  const selected=previewAssignment?[previewAssignment]:[setId+'-idle',setId+'-move',setId].flatMap(slot=>copy.assignments[slot]||[]);
  for(const a of selected){
   const index=copy.clips.findIndex(c=>c.id===a.clipId);if(index<0)continue;
   const source=copy.clips[index],clip=correctHandClip(THREE,model,THREE.AnimationClip.parse(source.data),copy.equipment.primaryHandPose);
   removeWorkshopRootTravel(clip,model,{locomotion:isWorkshopLocomotionClip(copy,source)});
   const mixer=new THREE.AnimationMixer(model);mixer.clipAction(clip).play();await prepared.bakeFlail(mixer,a,'clip__'+index);mixer.stopAllAction();mixer.uncacheRoot(model);
  }
 }
 const result={equipment:prepared.descriptors,asset_root:out.replaceAll('\\','/')+'/'};prepared.dispose();return result;
}
