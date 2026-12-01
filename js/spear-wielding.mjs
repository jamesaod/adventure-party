// AD&D 2E Complete Fighter's Handbook, Equipment, p. 93.
// Melee only. Missile damage continues through the existing missile resolver.
const SPEAR_IDS=new Set(['spear','spear-1','spear-2']);
export function isSpear(item){return !!item&&(item.catalogWeaponId==='spear'||item.rules?.catalogWeaponId==='spear'||SPEAR_IDS.has(item.catalogItemId)||SPEAR_IDS.has(item.appearanceId)||SPEAR_IDS.has(item.id));}
export function spearWielding(unit,item=null){
 const inventory=unit?.inventory||[];
 item??=inventory.find(i=>i.equipped&&i.slot==='weapon'&&i.startingLocation!=='off-hand');
 if(!isSpear(item))return null;
 const offHandOccupied=item.startingLocation==='off-hand'||inventory.some(i=>i!==item&&i.equipped&&(
  i.startingLocation==='off-hand'||['shield','offhand','offhand-weapon','off-hand-weapon','left-hand-weapon','off-hand','weapon','backup-weapon'].includes(i.slot)));
 return offHandOccupied?{handsRequired:1,poseProfileId:'one-handed-thrust',damageSM:'1d6',damageL:'1d8'}:
  {handsRequired:2,poseProfileId:'two-handed-spear',damageSM:'1d8+1',damageL:'2d6'};
}
export function workshopSpearWielding(equipment){
 const main={catalogItemId:equipment?.main,slot:'weapon',equipped:true};
 return spearWielding({inventory:[main,...['off','shield'].filter(k=>equipment?.[k]&&equipment[k]!=='none').map(k=>({slot:k==='shield'?'shield':'offhand',equipped:true}))]},main);
}
globalThis.adventurePartySpear={isSpear,wielding:spearWielding};
