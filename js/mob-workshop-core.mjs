import {REACTION_SLOTS,isReactionSlot} from './reaction-animation-slots.mjs';
import {assertActiveMob} from './retired-mob-models.mjs';
import {normalizeWeaponLoadouts} from './workshop-weapon-loadouts.mjs';
import {normalizeBackEquipment} from './studio-back-equipment.mjs?v=R238C312';
import {MODEL_UP_AXES} from './workshop-model-axis.mjs';
import {validateBowTiming} from './equipment-visual-states.mjs';
import {ensureCreature,creatureIssues,NATURAL_ACTIONS} from './mob-workshop-creature.mjs?v=scored-ai1';
import {WEAPON_ACTIONS,isIdleSlot,isMoveSlot,canonicalWeaponProfile} from './workshop-action-slots.mjs';
// Experimental authoring document. Independent of the production MOB registry.
import {normalizeModelAppearance} from './workshop-model-appearance.mjs';
export const WORKSHOP_SCHEMA='adventure-party.mob-workshop';
export const ACTION_SLOTS=[['idle','Idle'],['move','Move'],...WEAPON_ACTIONS.flatMap(([id,label])=>[[id+'-idle',label+' · Idle'],[id+'-move',label+' · Move'],[id,label+' · Attack']]),['throw-long-objects','Throw Long Objects'],['cast','Cast Spell'],['aim-fire-spell','Aim and Fire Spell'],...NATURAL_ACTIONS.map(([id,label])=>[id,label+' (creature)']),...REACTION_SLOTS,['death','Death variations']];
export const WORKSHOP_CLASSES=['fighter','paladin','ranger','mage','illusionist','cleric','druid','thief','bard'];
export const MODULES=[['model','Model & animations'],['equipment','Equipment Fitting'],['stats','Stats, abilities & behavior'],['loadout','Inventory and Loadout'],['spells','Spells & Magic'],['review','Review & export']];
export function newDraft(){return {schema:WORKSHOP_SCHEMA,version:1,name:'New MOB',raceId:'unspecified',gender:'unspecified',moraleOverride:null,templateType:'mob',classes:[],model:null,modelAppearance:{hue:0,contrast:1,brightness:1},height:1.85,inventoryItems:[],clips:[],assignments:{},equipment:{main:'none',off:'none',shield:'none',back:'none',armor:'',ammo:'',quantity:20,inventory:'',grips:{}},stats:{species:'Humanoid',hp:8,ac:10,thaco:20,move:12,morale:10,xp:0,str:10,dex:10,con:10,int:10,wis:10,cha:10,abilities:'',notes:''},capabilities:{melee:true,ranged:false,cast:false},checks:{ground:false,equipment:false},step:0,moduleOrderVersion:2};}
export function validateAssignment(a,clips){const c=clips.find(c=>c.id===a.clipId);if(!c||!Number.isFinite(a.start)||!Number.isFinite(a.end)||a.start<0||(a.mode==='pose'?a.end!==a.start:a.end<=a.start)||a.end>c.duration+.00001||!Number.isFinite(a.speed)||a.speed<.1||a.speed>4)throw Error('Invalid animation range or missing clip.');validateBowTiming(a);return a;}
export function assignClip(draft,slot,assignment){slot=legacySlot(slot);if(!ACTION_SLOTS.some(([id])=>id===slot))throw Error('Unknown action slot.');if(isIdleSlot(slot)&&assignment.mode!=='animation')assignment={...assignment,mode:'pose',end:assignment.start,loop:false,speed:1};if(isIdleSlot(slot))delete assignment.bowTiming;validateAssignment(assignment,draft.clips);draft.assignments[slot]=(slot==='death'||isReactionSlot(slot))?[...(draft.assignments[slot]||[]),structuredClone(assignment)]:[structuredClone(assignment)];}
export function readiness(d){ensureCreature(d);const required=['idle','move','one-handed-swing','death'];return [
 {label:'Model loaded',ok:!!d.model}, {label:'Name entered',ok:!!d.name?.trim()},
 {label:'Ground alignment reviewed',ok:d.checks.ground===true},
 ...required.map(key=>({label:ACTION_SLOTS.find(([id])=>id===key)[1]+' assigned',ok:!!d.assignments[key]?.length&&d.assignments[key].every(a=>{try{validateAssignment(a,d.clips);return true;}catch{return false;}})})),
 {label:'Weapon loadout probabilities total 100%',ok:(()=>{try{normalizeWeaponLoadouts(d.weaponLoadouts,{complete:true});return true;}catch{return false;}})()},
 {label:'Class selections valid',ok:['mob','character'].includes(d.templateType||'mob')&&Array.isArray(d.classes||[])&&(d.classes||[]).every((c,i,all)=>WORKSHOP_CLASSES.includes(c.id)&&Number.isInteger(c.level)&&c.level>=1&&c.level<=40&&all.findIndex(x=>x.id===c.id)===i)},
 {label:'Creature definition valid',ok:creatureIssues(d).errors.length===0},
 {label:'Statistics valid',ok:['ac','thaco','move','morale','xp','str','dex','con','int','wis','cha'].every(k=>Number.isFinite(d.stats[k]))&&d.stats.move>=0&&d.stats.morale>=2&&d.stats.morale<=20&&d.stats.xp>=0&&['str','dex','con','int','wis','cha'].every(k=>d.stats[k]>=(k==='int'?0:1)&&d.stats[k]<=25)}];}
export function validateDraft(d){assertActiveMob({draft:d});if(d?.schema!==WORKSHOP_SCHEMA||d.version!==1||!Array.isArray(d.clips)||!d.assignments||!d.equipment||!d.stats||!d.checks||!d.capabilities)throw Error('Not a MOB Workshop v1 project.');if(!Number.isFinite(d.height)||d.height<.2||d.height>15)throw Error('Invalid model height.');if(d.modelUpAxis!=null&&!MODEL_UP_AXES.includes(d.modelUpAxis))throw Error('Invalid model up axis.');if(d.moduleOrderVersion!==2){if(d.step===4)d.step=5;d.moduleOrderVersion=2;}if(d.weaponLoadouts)d.weaponLoadouts=normalizeWeaponLoadouts(d.weaponLoadouts);d.modelAppearance=normalizeModelAppearance(d.modelAppearance);normalizeBackEquipment({item:d.equipment.back??'auto'});ensureCreature(d);migrateAssignments(d);for(const [key,list] of Object.entries(d.assignments)){if(!ACTION_SLOTS.some(([id])=>id===key)||!Array.isArray(list))throw Error('Invalid action slot.');list.forEach(a=>validateAssignment(a,d.clips));}return d;}

function legacySlot(slot){return canonicalWeaponProfile(({melee:'one-handed-swing',ranged:'bow'})[slot]||slot);}
export function migrateAssignments(d){
 for(const old of ['melee','ranged'])if(d.assignments[old]){const key=legacySlot(old);if(!d.assignments[key]?.length)d.assignments[key]=d.assignments[old];delete d.assignments[old];}
 // Renaming a locomotion slot must not discard an already simulated flail.
 // Signatures include the assignment and fit, so mismatched records stay stale.
 for(const kind of ['idle','move'])for(const profile of ['one-handed-swing','one-handed-shield','dual-wield']){
  const records=d.flailPhysics?.bakes,old=records?.['armed-'+kind+':0'],key=profile+'-'+kind+':0';
  if(old&&!records[key])records[key]=structuredClone(old);
 }
 const stab=d.assignments['two-handed-thrust'];
 if(stab){for(const id of ['two-handed-spear','polearm'])if(!d.assignments[id]?.length)d.assignments[id]=structuredClone(stab);delete d.assignments['two-handed-thrust'];}
 for(const kind of ['idle','move']){const old=d.assignments['armed-'+kind];if(old){for(const [id] of WEAPON_ACTIONS)if(id!=='unarmed'&&!d.assignments[id+'-'+kind]?.length)d.assignments[id+'-'+kind]=structuredClone(old);delete d.assignments['armed-'+kind];}}
 for(const slot of Object.keys(d.assignments))if(isIdleSlot(slot)&&Array.isArray(d.assignments[slot]))d.assignments[slot]=d.assignments[slot].map(a=>a.mode==='animation'?a:({...a,mode:'pose',end:a.start,loop:false,speed:1}));
 return d;
}
export function resolveAssignment(d,slot){
 slot=legacySlot(slot);
 const valid=key=>(d.assignments[key]||[]).filter(a=>{try{validateAssignment(a,d.clips);return true;}catch{return false;}});
 const own=valid(slot);if(own.length)return {source:slot,assignments:own};
 if(slot==='flail'||slot==='flail-idle'||slot==='flail-move'){
  const suffix=slot.slice(5),shield=d.equipment?.shield&&d.equipment.shield!=='none';
  const shieldSlot='one-handed-shield'+suffix;
  if(shield&&valid(shieldSlot).length)return {source:shieldSlot,assignments:valid(shieldSlot)};
  return resolveAssignment(d,'one-handed-swing'+suffix);
 }
 if(isIdleSlot(slot)&&slot!=='idle')return resolveAssignment(d,'idle');
 if(isMoveSlot(slot)&&slot!=='move')return resolveAssignment(d,'move');
 if(slot==='throw-long-objects'&&valid('throw').length)return {source:'throw',assignments:valid('throw')};
 if(slot==='aim-fire-spell'&&valid('cast').length)return {source:'cast',assignments:valid('cast')};
 if(!['idle','move'].includes(slot)){const fallback=valid('one-handed-swing');if(fallback.length)return {source:'one-handed-swing',assignments:fallback};}
 return {source:'t-pose',assignments:[]};
}
