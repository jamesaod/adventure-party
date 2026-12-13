import {studioWeapon} from '../js/studio-equipment.mjs';
import {studioShield} from '../js/studio-shield.mjs';
import assert from 'node:assert/strict';
import {baselineFit} from './native-workshop-fits.mjs';
import {savedFit,saveFit} from '../js/mob-workshop-fit-store.mjs';
import fs from 'node:fs';import path from 'node:path';import {fileURLToPath} from 'node:url';
import {importLibraryAnimations} from './native-workshop-animation-library.mjs';import {buildNativeUnits} from './build-godot-slice.mjs';
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),out=path.join(repo,'native/godot/generated/reaction-lab');
const manifest=JSON.parse(fs.readFileSync(path.join(repo,'.local/kevin-animations/manifest.json'))),names=['Idle01','CombatDamage01','CombatDamage02','BlockShield01 - Loop','BlockShield01 - Hit','Parry1H01_L - Loop','Parry1H01_L - Hit','Parry1H01_R - Loop','Parry1H01_R - Hit','Dodge01','AttackShield01','AttackShield02','ParryDW01 - Loop','ParryDW01 - Hit','Parry2H01 - Loop','Parry2H01 - Hit','ParryPolearm01 - Loop','ParryPolearm01 - Hit'];
const units=[],maps={},equipmentInfo={};
for(const id of ['orc-warrior','wood-elf-archer','hill-giant']){
 const pack=JSON.parse(fs.readFileSync(path.join(repo,'data/mobs/'+id+'.workshop-unit.json'))),draft=pack.draft,bytes=fs.readFileSync(path.join(repo,pack.model.file));
 const sex=draft.gender==='female'?'F':'M';
 const entries=names.map(name=>{const c=manifest.clips.find(c=>c.sex===sex&&c.pack==='melee'&&c.name===name);if(!c)throw Error('Missing '+name);return c;});
 draft.clips=[];const imported=await importLibraryAnimations({repo,bytes,draft,source:'kevin',keys:entries.map(c=>c.sourceKey)});draft.clips=imported.clips;draft.assignments={};
 const assignment=i=>({clipId:draft.clips[i].id,start:0,end:draft.clips[i].duration,speed:1,loop:true});for(const [slot,i]of [['idle',0],['move',1],['one-handed-swing',6],['bow',6],['death',0]])draft.assignments[slot]=[assignment(i)];
 // Keep per-model/item fits from the MOB, including authored scale and hand pose.
 draft.equipment.main=id==='orc-warrior'?draft.equipment.main:'long-sword';
 draft.equipment.off='none';draft.equipment.shield='shield-orc';draft.equipment.back='none';
 const info={};
 for(const slot of ['main','shield']){
  const item=slot==='main'?studioWeapon(draft.equipment[slot]):studioShield(draft.equipment[slot]);
  const saved=savedFit(draft,slot);
  const fit=saved||(slot==='main'?await baselineFit(draft,bytes,slot):{leftHandShield:item.id,sizePercent:100,position:[0,0,0.04],rotation:[0,0,0],presetRevision:item.presetRevision});
  // The sword's 100→101 catalog revision must not erase a deliberate MOB fit.
  const applied={...fit,presetRevision:item.presetRevision};
  saveFit(draft,slot,applied);
  for(const key of ['position','rotation','sizePercent'])assert.deepEqual(savedFit(draft,slot)[key],fit[key]);
  info[slot]={item:item.id,label:item.label,source:saved?'Saved MOB fit':'Provisional reference fit',fit:applied};
 }
 equipmentInfo[id]=info;
 units.push({id,pack,modelBytes:bytes});maps[id]=Object.fromEntries(names.map((key,i)=>[key,'clip__'+i]));
}
const result=await buildNativeUnits({repo,out,units,preview:true});for(const unit of result.units){unit.reactionLab=maps[unit.id];unit.reactionLabEquipment=equipmentInfo[unit.id];for(const slot of ["main","shield"]){const e=unit.equipment.find(e=>e.slot===slot);assert.equal(e.item,equipmentInfo[unit.id][slot].item);assert.ok(e.matrix.every(Number.isFinite));}}fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify(result,null,2));console.log('REACTION_LAB_ASSETS_PASS',out);



