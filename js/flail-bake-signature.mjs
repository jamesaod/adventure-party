import {assignedFlailRows} from './workshop-animation-context.mjs';
const clipKeys=new WeakMap();
function clipKey(c){if(!clipKeys.has(c.data))clipKeys.set(c.data,JSON.stringify(c.data));return clipKeys.get(c.data);}
async function signature(d,row,tuning,fit,version){
 const common=[d.model,d.height,d.modelUpAxis,d.equipment.primaryHandPose,fit,tuning,row.assignment,clipKey(row.clip)];
 const data=version===7?[7,d.equipment.main,d.equipment.off,d.equipment.shield,d.equipment.grips,...common]:[6,...common];
 return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(JSON.stringify(data)))),x=>x.toString(16).padStart(2,'0')).join('');
}
export const flailSignature=(d,row,tuning,fit)=>signature(d,row,tuning,fit,7);
// Version 7 expanded equipment-context validation, but did not change the baked
// simulation. Upgrade only verified version-6 records at the restore boundary,
// before the user edits anything or equipment managers normalize saved fits.
export async function migrateSavedFlailBakes(d,resolve){
 if(d.equipment?.main!=='flail'||!d.flailPhysics?.tuning||!d.equipment.grips?.main)return 0;
 let migrated=0;
 for(const row of assignedFlailRows(d,resolve)){
  const record=d.flailPhysics.bakes?.[row.id];
  if(!record?.frames?.length||record.clipId!==row.clip.id)continue;
  if(record.signature!==await signature(d,row,d.flailPhysics.tuning,d.equipment.grips.main,6))continue;
  record.signature=await flailSignature(d,row,d.flailPhysics.tuning,d.equipment.grips.main);
  record.signatureVersion=7;migrated++;
 }
 return migrated;
}
