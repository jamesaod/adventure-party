import './workshop_plain_data.mjs';
import {characteristicRules} from "./characteristic_rules.mjs";
import {ensureRaceIdentity,raceProfile} from '../../js/racial-traits.mjs';
import {loadoutItems,normalizeWeaponLoadouts,sampleWeaponLoadout} from '../../js/workshop-weapon-loadouts.mjs';
import {quiverArrowOffset} from '../../js/quiver-arrow-settings.mjs';
import {bowArrowStateAt} from '../../js/equipment-visual-states.mjs';
import {applyTailoredAnimationLabels} from '../../js/tailored-animation-labels.mjs';
import {contextualAssignment} from '../../js/workshop-animation-context.mjs';
import {ITEM_CATALOG} from '../../js/item-catalog.mjs';
import {HIT_POINT_MODES,diceParts,hitPointSummary} from '../../js/workshop-hit-points.mjs';
import {readiness} from '../../js/mob-workshop-core.mjs';
import {equipmentSummary,creatureIssues} from '../../js/mob-workshop-creature.mjs';
import {timelineLayout,timelineHandles,sourceToTimeline,sourceToPlayback,playbackToTimeline,timelineToPlayback,editTimeline} from '../../js/animation-timeline.mjs';
import {MOVEMENT_TYPES,animationLibraryMetadata,filterAnimationClips,animationCategory,animationAttackType,animationSex,ANIMATION_CATEGORIES,ATTACK_TYPES} from '../../js/workshop-animation-browser.mjs';
// The original pure browser functions run inside embedded V8. No UI/DOM recreation.
export {groundFloor} from '../../js/house-ground.mjs';
export function evaluate(q){
 const model=q.model;
 if(q.op==='characteristics')return characteristicRules(q.draft);
 if(q.op==='graph-race-edit'){
  const d=q.draft;
  if(q.kind==='race'){d.raceId=q.value;d.moraleOverride=null;if(q.value!=='unspecified')d.stats.species=raceProfile(q.value).label;}
  else d.moraleOverride=q.value;
  ensureRaceIdentity(d);
  return {raceId:d.raceId,moraleOverride:d.moraleOverride,morale:d.stats.morale,species:d.stats.species};
 }
 if(q.op==='loadout-catalog')return loadoutItems().map(({id,name})=>({id,name}));
 if(q.op==='loadout-status'){
  const result={total:(q.draft.weaponLoadouts?.options||[]).reduce((n,r)=>n+Number(r.weight||0),0),errors:[],warnings:[]};
  try{normalizeWeaponLoadouts(q.draft.weaponLoadouts,{complete:true});}catch(e){result.errors.push(e.message);}
  const issues=creatureIssues(q.draft);result.errors.push(...issues.errors);result.warnings.push(...issues.warnings);
  return result;
 }
 if(q.op==='loadout-sample'){
  try{return {ok:true,sample:sampleWeaponLoadout(q.draft)}}catch(e){return {ok:false,error:e.message}}
 }
 if(q.op==='quiver-offsets')return Array.from({length:q.count},(_,i)=>quiverArrowOffset(i+1,q.spacing));
 if(q.op==='bow-state')return bowArrowStateAt(q.assignment,q.time);
 if(q.op==='hp')return {modes:HIT_POINT_MODES,parts:diceParts(q.draft.creature.combat.hitDice),summary:hitPointSummary(q.draft.stats,q.draft.creature.combat)};
 if(q.op==='report'){
  const d=q.draft,s=equipmentSummary(d),issues=creatureIssues(d);
  return {review:readiness(d),text:`AC: base ${s.baseAC}; natural ${s.naturalAC??'none'}; armor ${s.armorAC??'none'}; shield −${s.shieldBonus}; adjustment ${s.modifier}; result ${s.finalAC} (${d.creature.combat.acMode}).\nTHAC0: ${s.thaco} (authored).\nEquipped weapon damage: ${s.weapons.map(w=>`${w.name}: ${w.damageSM||'—'} / ${w.damageL||'—'}`).join('; ')||'None — assign inventory hand locations.'}\n\n${issues.errors.map(x=>'ERROR: '+x).join('\n')}\n${issues.warnings.map(x=>'NOTE: '+x).join('\n')}`};
 }
 if(q.op==='contextual-assignment')return contextualAssignment(q.draft,q.id);
 if(q.op==='inventory-location'){
  // Original renderInventory() location.onchange rule, using the same catalog.
  const item=q.items[q.index],chosen=q.location;
  const hands=(where,id)=>['main-hand','off-hand'].includes(where)&&ITEM_CATALOG[id]?.rules?.handsRequired===2?['main-hand','off-hand']:[where];
  return !(['main-hand','off-hand'].includes(chosen)&&q.items.some((other,j)=>j!==q.index&&hands(other.location,other.id).some(h=>hands(chosen,item.id).includes(h))));
 }
 if(q.op==='timeline')return {...timelineLayout(model),handles:timelineHandles(model).map(h=>({...h,position:sourceToTimeline(model,h.segmentId,h.value)})),cursor:playbackToTimeline(model,q.time||0)};
 if(q.op==='edit')return editTimeline(model,q.id,q.value);
 if(q.op==='seek')return timelineToPlayback(model,q.value);
 if(q.op==='source-playback')return sourceToPlayback(model,q.id,q.value);
 if(q.op==='animation-metadata')return q.clips.map(animationLibraryMetadata);
 if(q.op==='filters')return {categories:ANIMATION_CATEGORIES,attacks:ATTACK_TYPES,movements:MOVEMENT_TYPES};
 if(q.op==='clips'||q.op==='browser-state'){
  const loaded=applyTailoredAnimationLabels(q.clips.map((c,index)=>({...c,index,loaded:true})));
  const keys=new Set(loaded.map(c=>c.sourceKey).filter(Boolean));
  const clips=[...loaded.map(c=>({...c,sourceGroup:c.tailoredLibrary?'tailored':c.sourceLibrary==='kevin'?'kevin':c.sourceLibrary==='shared'?'shared':'loaded'})),
   ...(q.library?.kevin||[]).filter(c=>!keys.has(c.sourceKey)).map(c=>({...c,index:-1,id:'kevin:'+c.sourceKey,name:c.displayName||`Kevin ${c.pack} ${c.sex} · ${c.name}`,sourceGroup:c.tailoredLibrary?'tailored':'kevin',librarySource:'kevin',libraryKey:c.sourceKey})),
   ...(q.library?.shared||[]).filter(c=>!loaded.some(d=>d.name===c.label)).map(c=>({...c,index:-1,id:'shared:'+c.file,name:c.label,sourceGroup:'shared',librarySource:'shared',libraryKey:c.file}))];
  const candidates=clips.filter(c=>(!q.source||(q.source==='loaded'?c.loaded:c.sourceGroup===q.source))&&(!q.sex||animationSex(c)===q.sex));
  const counts=new Map();for(const c of candidates){const category=animationCategory(c);counts.set(category,(counts.get(category)||0)+1);}
  const category=counts.has(q.category)?q.category:'';
  const matches=filterAnimationClips(candidates,q.op==='browser-state'?{...q,category}:q).sort((a,b)=>q.sort==='duration'&&q.source!=='tailored'?(Number(a.duration)||0)-(Number(b.duration)||0):a.name.localeCompare(b.name,undefined,{numeric:true})).map(c=>({id:c.id,index:c.index,name:c.name,duration:c.duration,category:animationCategory(c),attackType:animationAttackType(c),sex:animationSex(c),...(c.librarySource?{librarySource:c.librarySource,libraryKey:c.libraryKey}:{})}));
  if(q.op==='clips')return matches;
  return {clips:matches,total:candidates.length,category,categories:[['',`All categories (${candidates.length})`],...ANIMATION_CATEGORIES.filter(([id])=>counts.has(id)).map(([id,label])=>[id,`${label} (${counts.get(id)})`])]};
 }
 throw Error('Unknown Workshop operation: '+q.op);
}
