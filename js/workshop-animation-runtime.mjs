import {captureWorkshopActorState} from './combat-workshop-actor-state.mjs';
import {spearWielding} from './spear-wielding.mjs';
import {isIdleSlot,isMoveSlot,canonicalWeaponProfile} from './workshop-action-slots.mjs';
import {ITEM_CATALOG} from './item-catalog.mjs';
import {ACTION_SLOTS,resolveAssignment} from './mob-workshop-core.mjs';

// Pure presentation selection. Death choice is retained per death, never rerolled
// independently by the body, shadow and outline render passes.
export function createWorkshopAnimationSelector(draft,{random=Math.random,weaponProfile=null,preparedAssignments=false,onDeathDuration=(entity,duration)=>{entity.deathAnimationDurationMs=duration;}}={}){
 // Combat assets have fixed authored assignments. Editable callers keep live resolution.
 const prepared=preparedAssignments?new Map(ACTION_SLOTS.map(([slot])=>[slot,resolveAssignment(draft,slot).assignments])):null;
 const deaths=new WeakMap();
 return function select(source,pose,walkSeconds,now){
  const entity=captureWorkshopActorState(source);
  let slot=pose,elapsed=0;
  if(entity&&!entity.alive&&Number.isFinite(entity.deathPresentationStartedAt)){
   slot='death';elapsed=Math.max(0,(now-entity.deathPresentationStartedAt)/1000);
  }else if(slot==='death'&&entity?.alive){
   // Sleep/unconsciousness has its own clock; stale walking/attack time must not win.
   elapsed=Math.max(0,(now-(entity.fallingPoseStartedAt??now))/1000);
  }else if(slot==='cast'&&entity?.r230CastingToken){elapsed=Math.max(0,(now-(entity.castingPoseStartedAt??now))/1000);}
  else if(Number.isFinite(walkSeconds)){slot='move';elapsed=Math.max(0,walkSeconds);}
  else if(isIdleSlot(slot))elapsed=0;
  else elapsed=Math.max(0,(now-(entity?.poseStartedAt??now))/1000);
  const spear=spearWielding(entity);
  if(spear&&['one-handed-thrust','two-handed-thrust','two-handed-spear','dual-wield'].includes(slot))slot=spear.poseProfileId;
  // Optional weapon-in-hand locomotion; a tree hauler is unarmed until pickup.
  const armed=entity?.treeHauler?!!entity.carriedTreeLog:!!entity?.carriedTreeLog||!!entity?.inventory?.some(i=>i.equipped&&['weapon','backup-weapon'].includes(i.slot));
  if(slot==='idle'||slot==='move'){
   const held=entity?.inventory?.filter(i=>i.equipped&&['weapon','backup-weapon'].includes(i.slot))||[];
   const main=held.find(i=>i.startingLocation!=='off-hand')||held[0],item=ITEM_CATALOG[main?.catalogItemId];
   let profile=entity?.carriedTreeLog?'two-handed-swing':armed?canonicalWeaponProfile(item?.rules?.poseProfileId||item?.appearance?.poseProfileId||main?.weaponPoseProfileId||weaponProfile||'one-handed-swing'):'unarmed';
   if(armed&&!spear&&!entity?.carriedTreeLog&&held.length>1)profile='dual-wield';
   else if(profile==='one-handed-swing'&&entity?.inventory?.some(i=>i.equipped&&(i.type==='Shield'||i.slot==='shield')))profile='one-handed-shield';
   if(main?.catalogItemId==='flail'&&!entity?.carriedTreeLog)profile='flail';
   slot=(spear?.poseProfileId||profile)+'-'+slot;
  }
  const choices=prepared?.get(slot)??resolveAssignment(draft,slot).assignments;
  let index=0;
  if(slot==='death'&&entity){let record=deaths.get(source);if(!record||record.at!==(entity.alive?entity.fallingPoseStartedAt:entity.deathPresentationStartedAt)){record={at:entity.alive?entity.fallingPoseStartedAt:entity.deathPresentationStartedAt,index:Math.min(choices.length-1,Math.floor(random()*choices.length))};deaths.set(source,record);}index=record.index;}
  const assignment=choices[index];if(!assignment)return {slot,time:0,animating:false,key:'t-pose'};
  if(slot==='death'&&entity&&!entity.alive)onDeathDuration(source,(assignment.end-assignment.start)/assignment.speed*1000);
  if(slot==='death'&&entity?.alive===false&&entity.giantClubProneDeath&&Number.isFinite(entity.deathPresentationStartedAt)){onDeathDuration(source,0);return {slot,assignment,time:assignment.end,animating:false,key:slot+':'+assignment.clipId+':'+assignment.end};}
  const length=assignment.end-assignment.start,loop=isMoveSlot(slot)||(assignment.loop&&!['death','aim-fire-spell'].includes(slot));
  const local=elapsed*assignment.speed;
  // Combat holds idle at its authored start pose so body/shadow/outline caches stay stable.
  // Workshop retains the authored animation choice for preview and future use.
  const frozen=isIdleSlot(slot)||assignment.mode==='pose';
  const time=frozen?assignment.start:assignment.start+(loop&&length>0?local%length:Math.min(length,local));
  return {slot,assignment,time,animating:!frozen&&(loop||local<length),key:slot+':'+assignment.clipId+':'+time};
 };
}


// The legacy resolver has preparation and impact phases. A Workshop attack is
// one continuous clip; preserve its clock across that phase boundary.
export function workshopAttackTiming(draft,slot){
 const a=resolveAssignment(draft,slot).assignments[0];
 const total=a&&a.mode!=='pose'?(a.end-a.start)/a.speed*1000:500;
 const windup=slot==='bow'&&a?.bowTiming?(a.bowTiming.release-a.start)/a.speed*1000:Math.min(250,total/2);
 return {windupDurationMs:windup,actionDurationMs:Math.max(0,total-windup)};
}
export function workshopPoseStart(unit,pose,now){
 if(pose==='windup'){unit.workshopAttackStartedAt=now;return now;}
 if(pose==='attack'&&Number.isFinite(unit.workshopAttackStartedAt)){
  const start=unit.workshopAttackStartedAt;delete unit.workshopAttackStartedAt;
  return start;
 }
 delete unit.workshopAttackStartedAt;return now;
}

globalThis.adventurePartyWorkshopAnimation={poseStart:workshopPoseStart};
