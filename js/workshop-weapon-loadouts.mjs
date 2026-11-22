import {ITEM_CATALOG} from './item-catalog.mjs';
import {distribution} from './mob-generation.mjs';
export const loadoutItems=()=>Object.values(ITEM_CATALOG).filter(i=>['weapon','shield','ammo'].includes(i.category)).sort((a,b)=>a.name.localeCompare(b.name));
export function normalizeWeaponLoadouts(value,{complete=false}={}){
 if(value==null)return {enabled:false,options:[]};
 if(typeof value.enabled!=='boolean')throw Error('Invalid weapon loadout mode.');
 const options=distribution(value.options,row=>{
  if(typeof row.label!=='string'||row.label.length>100)throw Error('Loadout names must be at most 100 characters.');
  if(!Array.isArray(row.items)||row.items.length>100)throw Error('Invalid loadout items.');
  const items=row.items.map(item=>{
   if(!['weapon','shield','ammo'].includes(ITEM_CATALOG[item.id]?.category))throw Error('Choose a catalog weapon, shield or ammunition.');
   if(!Number.isInteger(item.quantity)||item.quantity<1||item.quantity>9999)throw Error('Loadout quantities must be 1–9999.');
   if(!['main-hand','off-hand','back','inventory'].includes(item.location))throw Error('Invalid loadout starting location.');
   return {id:item.id,quantity:item.quantity,location:item.location};
  });
  return {label:row.label,items};
 },'Weapon loadout',{complete:complete&&value.enabled});
 return {enabled:value.enabled,options};
}
export function weaponLoadoutInventories(draft,{complete=false}={}){
 const table=normalizeWeaponLoadouts(draft.weaponLoadouts,{complete});
 const base=draft.inventoryItems||[];
 return table.enabled?table.options.map(row=>({label:row.label,weight:row.weight,items:[...base,...row.items]})):[{label:'Fixed inventory',weight:100,items:base}];
}
export function sampleWeaponLoadout(draft,random=Math.random){
 const table=normalizeWeaponLoadouts(draft.weaponLoadouts,{complete:true});
 if(!table.enabled)return {inventory:structuredClone(draft.inventoryItems||[]),label:null};
 const roll=random();if(!Number.isFinite(roll)||roll<0||roll>=1)throw Error('Random source must return [0,1).');
 let threshold=0;
 for(const row of table.options){threshold+=row.weight;if(roll*100<threshold)return {inventory:structuredClone([...(draft.inventoryItems||[]),...row.items]),label:row.label};}
 throw Error('Weapon loadout probabilities must total 100%.');
}
