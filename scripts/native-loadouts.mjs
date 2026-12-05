import {normalizeWeaponLoadouts,sampleWeaponLoadout} from '../js/workshop-weapon-loadouts.mjs';
import {ITEM_CATALOG} from '../js/item-catalog.mjs';
import {savedFit} from '../js/mob-workshop-fit-store.mjs';
export function nativeLoadoutDrafts(draft){
 const table=normalizeWeaponLoadouts(draft.weaponLoadouts,{complete:true});
 if(!table.enabled)return [];
 let cumulative=0;
 return table.options.map((row,index)=>{
  const roll=(cumulative+row.weight/2)/100;cumulative+=row.weight;
  if(row.weight<=0) return null;
  const selected=sampleWeaponLoadout(draft,()=>roll),copy=structuredClone(draft);
  copy.weaponLoadouts={enabled:false,options:[]};copy.inventoryItems=selected.inventory;
  const main=selected.inventory.filter(i=>i.location==='main-hand'&&ITEM_CATALOG[i.id]?.category==='weapon');
  const off=selected.inventory.filter(i=>i.location==='off-hand');
  if(main.length!==1||off.length>1||off.some(i=>ITEM_CATALOG[i.id]?.category!=='shield'))throw Error('Native loadouts require one main-hand weapon and at most one off-hand shield');
  copy.equipment.main=ITEM_CATALOG[main[0].id].appearance?.studioId;
  copy.equipment.off='none';copy.equipment.shield=off.length?ITEM_CATALOG[off[0].id].appearance?.studioId:'none';
  if(!copy.equipment.main||!savedFit(copy,'main'))throw Error('Missing saved loadout weapon fit: '+main[0].id);
  copy.equipment.grips.main=savedFit(copy,'main');
  return {index,label:row.label,weight:row.weight,draft:copy};
 }).filter(Boolean);
}
