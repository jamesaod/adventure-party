import {workshopSpearWielding} from './spear-wielding.mjs';
import {canonicalWeaponProfile} from './workshop-action-slots.mjs';
import {ITEM_CATALOG} from './item-catalog.mjs';
export function animationRangeKey(a){return JSON.stringify([a?.clipId,a?.start,a?.end,a?.speed||1,!!a?.loop,a?.mode==='pose'?'pose':'animation']);}
export function assignedFlailRows(d,resolve){
 const legacy=Object.keys(d.assignments||{}).some(s=>s.startsWith('armed-'))?['armed-idle','armed-move']:[];
 const slots=[...new Set([...legacy,'idle','one-handed-swing-idle','move','one-handed-swing-move','one-handed-swing','one-handed-shield','hit','death',...Object.keys(d.assignments||{})])];
 return slots.flatMap(slot=>{const r=resolve(d,slot);return r.assignments.map((assignment,i)=>({id:slot+':'+i,slot,assignment,source:r.source,clip:d.clips.find(c=>c.id===assignment.clipId)}));}).filter(r=>r.clip);
}
export function contextualAssignment(d,clipId){
 const item=ITEM_CATALOG[d.equipment.main],profile=workshopSpearWielding(d.equipment)?.poseProfileId||canonicalWeaponProfile(item?.rules?.poseProfileId||item?.appearance?.poseProfileId);
 const preferred=d.equipment.shield&&d.equipment.shield!=='none'&&profile==='one-handed-swing'?'one-handed-shield':profile;
 const slots=[...(d.equipment.main==='flail'?['flail','flail-idle','flail-move']:[]),preferred,profile,preferred+'-idle',preferred+'-move',profile+'-idle',profile+'-move','idle','move',...Object.keys(d.assignments||{})].filter(Boolean);
 for(const slot of slots){const a=d.assignments[slot]?.find(a=>a.clipId===clipId);if(a)return a;}return null;
}
export function matchingFlailRow(d,resolve,assignment){if(d.equipment.main!=='flail'||!assignment)return null;return assignedFlailRows(d,resolve).find(r=>animationRangeKey(r.assignment)===animationRangeKey(assignment))||null;}
