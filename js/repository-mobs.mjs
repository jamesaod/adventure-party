import {assertActiveMob} from './retired-mob-models.mjs';
import {autoEquipBestShield} from './auto-shield.mjs';
if(typeof window!=='undefined')window.adventurePartyAutoShield=autoEquipBestShield;
import * as armorRules from './armor-rules.mjs?v=R238C274';
if(typeof window!=='undefined')window.adventurePartyArmorRules=armorRules;
import {loadMobLibrary,encounterReadiness} from './mob-library.mjs?v=prepared-spells1';
import {generateMobRules} from './mob-class-rules.mjs?v=R238C203';
import {sampleGeneration} from './mob-generation.mjs?v=R238C204';
import {resolveEquipmentLibrary} from './equipment-library-core.mjs?v=R238C204';
import {normalizeMobDefinition} from './mob-definition.mjs?v=R238C204';
import {poseWithFallback} from './pose-fallbacks.mjs?v=R238C176';
import {spriteLayoutDimensions} from './sprite-layouts.mjs?v=R238C202';
import {CAMERA_ELEVATION} from './studio-core.mjs?v=R238C99';
import {isWorkshopUnit} from './workshop-unit-package.mjs?v=scored-ai1';
import {createWorkshopRepositoryMob} from './workshop-repository-mob.mjs?v=scored-ai1';

export function createRepositoryMob(template,catalog){
 assertActiveMob(template);
 if(isWorkshopUnit(template))return createWorkshopRepositoryMob(template);
 template=normalizeMobDefinition(template);
 const ITEM_CATALOG=resolveEquipmentLibrary(template.references.equipmentLibrary);
 const entry=catalog.models.find(m=>m.id===template.modelId);
 if(!entry)throw Error('Repository MOB model is missing: '+template.modelId);
 const model={modelId:entry.id,modelUrl:'../'+entry.file,modelHash:'catalog:'+entry.id+':'+entry.file,animationLibrary:entry.animationLibrary};
 function apply(unit,rng=Math.random){
  const sample=sampleGeneration(template.mob.generation,rng,ITEM_CATALOG),rules=template.character.rules;
  const match=/^(\d+)d(\d+)([+-]\d+)?$/.exec(rules.hitDice);
  if(rules.hpMode==='rolled'&&!match)throw Error('Unsupported repository MOB hit dice: '+rules.hitDice);
  const hp=rules.maxHp;
  Object.assign(unit,{repositoryMobId:template.id,sizeCategory:template.mob.size,heightInches:template.mob.heightInches,species:template.mob.species.toLowerCase(),footprintId:template.mob.footprint,repositoryMobModel:model,name:template.name,classId:sample.classId,level:sample.level,abilities:structuredClone(template.character.abilities),hp,maxHp:hp,ac:rules.ac,authoredBaseAc:rules.ac,unarmoredAc:rules.ac,thaco:rules.thaco,move:rules.move,authoredMove:rules.move,attacksPerRound:rules.attacksPerRound,morale:rules.morale,moraleLabel:String(rules.morale),xpValue:rules.xpValue,hitDiceLabel:rules.hitDice,hitDiceValue:match?+match[1]:1,brightLightAttackPenalty:template.mob.specialAbilities.includes('bright-light-penalty')?-1:0});
  unit.inventory=sample.equipment.map(e=>{const item=ITEM_CATALOG[e.itemId];return {name:item.name,type:({shield:'Shield',weapon:'Weapon',armor:'Armor',item:'Item'})[item.category],slot:item.slot,qty:e.quantity||1,equipped:e.slot!=='inventory',equippable:true,catalogItemId:item.id,catalogWeaponId:item.rules.catalogWeaponId,catalogArmorId:item.rules.catalogArmorId,appearanceId:item.appearance?.appearanceId||null,weaponPoseProfileId:item.rules?.poseProfileId||item.appearance?.poseProfileId,...item.rules};});
  // Legacy templates omit ammunition. Seed their initial supply once at generation,
  // never during an equipment refresh or an AI weapon switch.
  for(const item of unit.inventory){
   const ammo=({bow:['arrows','Arrows'],'direct-fire':['bolt-light','Light bolts'],sling:['sling-bullet','Sling bullets']})[item.weaponPoseProfileId];
   if(ammo&&!unit.inventory.some(i=>i.type==='Ammo'&&i.catalogWeaponId===ammo[0]))unit.inventory.push({name:ammo[1],type:'Ammo',catalogWeaponId:ammo[0],qty:10,equipped:false,equippable:false});
  }
  Object.assign(unit,generateMobRules(template,sample,rng));
  return unit;
 }
 function recipe(unit){
  const library=template.references.poseLibrary,appearance=template.references.studioAppearance||library.studioAppearance;
  const weapon=unit.inventory.find(i=>i.slot==='weapon'&&i.equipped),profileId=ITEM_CATALOG[weapon?.catalogItemId]?.rules?.poseProfileId||ITEM_CATALOG[weapon?.catalogItemId]?.appearance?.poseProfileId||'one-handed-swing';
  const poses={};for(const pose of ['ready','windup','attack','falling','prone','casting-windup','cast']){const resolved=poseWithFallback(library.profiles,library.sharedActionGroups,profileId,pose);if(resolved)poses[pose]={...resolved.sample,gripCorrection:null};}
  const render=template.references.spriteSets?.[profileId]?.poses?.ready?.render||template.references.spriteSets?.['one-handed-swing']?.poses?.ready?.render;
  // Portable pose libraries have no sprite camera. Fit the normalized rest body once.
  const portable=!render;
  const camera=render||{heading:0,upAxis:'Y',frameHeight:3.15,center:[0,1,0],...appearance};
  const studioWeaponId=ITEM_CATALOG[weapon?.catalogItemId]?.appearance?.studioId;
  const grip=(entry.weaponAttachmentProfileIds||[]).map(id=>catalog.weaponAttachmentProfiles?.[id]).find(p=>p?.weaponIds?.includes(studioWeaponId));
  const factor=appearance.modelScalePercent*appearance.hexScalePercent/10000;
  const frame=spriteLayoutDimensions(appearance.footprint,200,appearance.modelScalePercent,appearance.hexScalePercent);
  frame.anchorX=frame.width/2;frame.anchorY=frame.height/2*(1+2*camera.center[1]*Math.cos(CAMERA_ELEVATION)/camera.frameHeight);
  return {source:'repository-mob:'+template.id,model,poseProfile:{id:template.id+':'+profileId,version:library.revision,poses},renderSettings:{source:'repository-mob',heightInches:template.mob.heightInches,frame,modelScalePercent:appearance.modelScalePercent,hexScalePercent:appearance.hexScalePercent,layoutId:appearance.footprint,resolutionPercent:200,transform:{normalizeRest:true,fitRest:portable,placement:{position:[0,0,0],scale:1},heading:camera.heading,upAxis:camera.upAxis,frameHeight:camera.frameHeight/factor,center:camera.center.map(v=>v/factor)},weaponAttachmentProfile:grip?{...grip,weaponId:studioWeaponId}:null,lighting:camera.lighting,equipment:camera.equipment,shield:camera.shield,offHandEquipment:camera.offHandEquipment,appearanceRecolor:appearance.appearanceRecolor,style:{brightness:1,contrast:1,hue:0,saturation:1,outline:0}}};
 }
 return {apply,recipe,template};
}
export function createRepositoryMobRegistry(templates,catalog){
 const entries=new Map(templates.map(t=>[t.id,createRepositoryMob(t,catalog)]));
 if(entries.size!==templates.length)throw Error('Duplicate repository MOB ID.');
 const defaultMob=entries.get('orc-warrior')||entries.values().next().value;
 return {apply:(unit,rng,id)=>{const api=id?entries.get(id):defaultMob;if(!api)throw Error('Unknown repository MOB: '+id);return api.apply(unit,rng);},
 recipe:unit=>{const api=entries.get(unit.repositoryMobId);if(!api)throw Error('Unknown repository MOB: '+unit.repositoryMobId);return api.recipe(unit);}};
}
if(typeof window!=='undefined'&&document.getElementById('buildMetadata')){
 const {library,catalog,manifest}=await loadMobLibrary();
 const aliases=new Map(manifest.mobs.map(m=>[m.encounterType,m.id]));
 const runtimeEntries=new WeakMap();
 const apiFor=id=>{const mob=library.get(id);if(!mob)throw Error('MOB was deleted or is unavailable: '+id);let api=runtimeEntries.get(mob);if(!api){api=createRepositoryMob(mob,catalog);runtimeEntries.set(mob,api);}return api;};
 window.adventurePartyRepositoryMobs={
  apply:(unit,rng,id)=>apiFor(id||'orc-warrior').apply(unit,rng),
  recipe:unit=>apiFor(unit.repositoryMobId).recipe(unit),
  get:id=>library.get(id),canTest:id=>{const mob=library.get(id);return !!mob&&encounterReadiness(mob,catalog).ready;},
  choices:()=>library.available().map(m=>['mob:'+m.id,m.name]),
  managedTypes:[...aliases.keys()],
  catalog
 };
}
