import {ITEM_CATALOG} from './item-catalog.mjs';
import {resolveArmorItem} from './armor-rules.mjs?v=R238C274';
const TWO_HANDED=new Set(['sword-two-handed','staff','quarterstaff','halberd','pole-arm','pike','flail-heavy','hammer-war-heavy','bow-short','bow-long','crossbow-light','crossbow-heavy']);
const ONE_HANDED=new Set(['axe-battle','axe-hand','club','dagger','dart','flail-light','hammer-war-light','javelin','lance','mace-heavy','mace-light','morning-star','scimitar','sword-scimitar','spear','sword-bastard','sword-broad','sword-long','sword-short','trident','sling']);
export function weaponHands(item){
 if(!item)return null;
 const base=ITEM_CATALOG[item.catalogItemId],hands=item.handsRequired??item.rules?.handsRequired??base?.rules?.handsRequired??base?.appearance?.handsRequired;
 if(hands===1||hands===2)return hands;
 const id=item.catalogMissileWeaponId||item.catalogWeaponId;
 if(TWO_HANDED.has(id)||['bow','direct-fire','two-handed-swing','staff'].includes(item.weaponPoseProfileId))return 2;
 if(ONE_HANDED.has(id)||['one-handed-swing','one-handed-thrust','sling'].includes(item.weaponPoseProfileId))return 1;
 return null;
}
// Gameplay policy: choose protection first, then coverage; never stack shields.
export function autoEquipBestShield(unit,{armorLookup=()=>null}={}){
 const inventory=unit?.inventory||[],primary=inventory.find(i=>i.slot==='weapon'&&i.equipped&&i.startingLocation!=='off-hand');
 const shields=inventory.filter(i=>i.slot==='shield');
 const classes=unit?.classes?.map(c=>c.id)||[],classId=unit?.classId;
 const prohibited=classes.length?classes.every(id=>['mage','wizard','thief'].includes(id)):['mage','wizard','thief'].includes(classId)||/^none$|^no shield/i.test(unit?.allowedShields||'');
 const hands=weaponHands(primary);
 if(hands!==1||prohibited){
  if(hands===2||prohibited)for(const s of shields)s.equipped=false;
  return null;
 }
 let best=null,bestRank=null;
 for(const shield of shields){
  if(shield.equippable===false||(shield.qty??shield.quantity??1)<=0||shield.broken||shield.destroyed)continue;
  if(shield.allowedRaces?.length&&!shield.allowedRaces.includes(unit.species))continue;
  if(shield.allowedClasses?.length&&!shield.allowedClasses.some(id=>id===classId||classes.includes(id)))continue;
  const base=ITEM_CATALOG[shield.catalogItemId]?.rules||{},rules=resolveArmorItem({...base,...shield},armorLookup);
  const rank=[rules.acBonus,rules.maxProtectedAttacksPerRound??0,shield.equipped?1:0];
  if(!bestRank||rank.some((v,i)=>v>bestRank[i]&&rank.slice(0,i).every((n,j)=>n===bestRank[j]))){best=shield;bestRank=rank;}
 }
 if(!best){for(const shield of shields)shield.equipped=false;return null;}
 for(const shield of shields)shield.equipped=shield===best;
 for(const item of inventory)if(item!==primary&&item.equipped&&['weapon','off-hand'].includes(item.slot))item.equipped=false;
 return best;
}
