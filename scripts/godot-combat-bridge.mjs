import {characteristicRules} from "./godotjs-battlefield/characteristic_rules.mjs";
import {strengthMods} from "./godotjs-battlefield/ability_rules.mjs";
// Explicit native test loadout: gameplay inventory must match imported held meshes.
// Weighted loadouts are resolved into matching prepared definitions by the build pipeline.
import vm from 'node:vm';
import {autoEquipBestShield} from '../js/auto-shield.mjs';
import {racialWeaponBonuses} from '../js/racial-traits.mjs';
import {readCombatFixture,extractCombatFunction} from './combat-test-source.mjs';
import {instantiateWorkshopCombat} from '../js/workshop-combat-contract.mjs';
import {ITEM_CATALOG} from '../js/item-catalog.mjs';
import {createWorkshopAnimationSelector} from '../js/workshop-animation-runtime.mjs';
import {canonicalWeaponProfile} from '../js/workshop-action-slots.mjs';
import * as armor from '../js/armor-rules.mjs';
const source=readCombatFixture(new URL('../js/adventure-party.js',import.meta.url),'utf8');
const ctx={window:{adventurePartyArmorRules:armor},Number,Math};
vm.createContext(ctx);
for(const name of ['WEAPON_CATALOG','MISSILE_WEAPON_CATALOG','ARMOR_CATALOG','DEXTERITY_TABLE']){
 const start=source.indexOf('const '+name+'=');
 const end=source.indexOf('\n};',start)+3;
 if(start<0||end<3)throw Error('Cannot extract production '+name);
 vm.runInContext(source.slice(start,end),ctx);
}
for(const name of ['clamp','dexterityAdjustments','calculateArmorClass','getArmorCatalogEntry','getWeaponCatalogEntry','getMissileCatalogEntry'])vm.runInContext(extractCombatFunction(source,name),ctx);
export function nativeCombatDefinition(draft,equipment){
 const resolved=draft.characteristicRules?characteristicRules(draft):null;
 const copy=resolved?resolved.draft:structuredClone(draft);
 copy.weaponLoadouts=undefined;
 copy.inventoryItems=(copy.inventoryItems||[]).map(i=>({...i,location:['main-hand','off-hand'].includes(i.location)?'back':i.location}));
 const main=equipment.find(e=>e.slot==='main');
 const item=Object.values(ITEM_CATALOG).find(i=>i.category==='weapon'&&i.appearance?.studioId===main?.item);
 if(!item)throw Error('No combat catalog match for native weapon '+main?.item);
 const owned=copy.inventoryItems.find(i=>i.id===item.id);
 if(owned)owned.location='main-hand';else copy.inventoryItems.push({id:item.id,quantity:1,location:'main-hand'});
 const unit=instantiateWorkshopCombat(copy,{id:'native-template',random:()=>0});
 if(equipment.some(e=>e.slot==='shield'))autoEquipBestShield(unit,{armorLookup:ctx.getArmorCatalogEntry});
 const held=unit.inventory.find(i=>i.slot==='weapon'&&i.equipped);
 const weapon=ctx.getWeaponCatalogEntry(held.catalogWeaponId);
 unit.exceptionalStrength=resolved?.exceptional||0;
 const movement=armor.inventoryMovement(unit,i=>ctx.getArmorCatalogEntry(i.catalogArmorId)||ctx.getWeaponCatalogEntry(i.catalogWeaponId)||ctx.getMissileCatalogEntry(i.catalogMissileWeaponId||i.catalogWeaponId));
 const ac=resolved?resolved.effectiveAC:ctx.calculateArmorClass(unit);
 const missile=ctx.getMissileCatalogEntry(held.catalogMissileWeaponId);
 const racial=racialWeaponBonuses({...unit,missileCatalogId:held.catalogMissileWeaponId},'missile');
 const meleeRacial=racialWeaponBonuses({...unit,weaponCatalogId:held.catalogWeaponId},'melee');
 const ranged=missile?{catalogId:missile.id,increment:missile.rangeIncrementFt/10,maximum:missile.rangeIncrementFt/10*3,rate:missile.rateOfFire,ammo:unit.inventory.filter(i=>i.type==='Ammo'&&i.catalogWeaponId===missile.ammoId).reduce((sum,i)=>sum+i.qty,0),hitBonus:ctx.dexterityAdjustments(unit.stats.dex).missile+racial.hit,damageBonus:racial.damage,damageSM:missile.damageSM,damageL:missile.damageL}:null;
 if(ranged&&(!/^bow-/.test(missile.id)||!Number.isInteger(ranged.rate)))throw Error('Native ranged family not yet supported');
 // Production repository mobs inherit zero base hit/damage bonuses; these two
 // imported definitions have STR 10. Fail rather than silently generalizing.
 const strength=strengthMods(unit.stats.str,resolved?.exceptional||0);
 let profile=main.item==='flail'?'flail':canonicalWeaponProfile(item.rules?.poseProfileId||item.appearance?.poseProfileId||held.weaponPoseProfileId||'one-handed-swing');
 if(profile==='one-handed-swing'&&equipment.some(e=>e.slot==='shield'))profile='one-handed-shield';
 const selector=createWorkshopAnimationSelector(copy,{weaponProfile:profile});
 const actionSlots={idle:selector(unit,'idle',undefined,0).slot,move:selector(unit,'move',0,0).slot,attack:profile};
 return {saves:unit.saves,characteristicAdjustments:resolved?{mentalSave:resolved.mentalSave,racialSave:resolved.racialSave,constitution:resolved.constitution,charisma:resolved.charisma,wisdom:resolved.wisdom,intelligence:resolved.intelligence}:null,attackBudget:{kind:'repository',rate:unit.attacksPerRound||1},actionSlots,ranged,behavior:structuredClone(unit.workshopDefinition.behavior||{}),morale:unit.morale,moraleOverride:unit.moraleOverride,intelligence:unit.stats.int,raceId:unit.raceId,name:unit.name,ac,thaco:unit.thaco,move:movement.move,size:unit.sizeCategory,dexDefense:ctx.dexterityAdjustments(unit.stats.dex).defensive,shieldBonus:unit.inventory.filter(i=>i.slot==='shield'&&i.equipped).reduce((n,i)=>n+armor.resolveArmorItem(i,ctx.getArmorCatalogEntry).acBonus,0),attackBonus:(held.magicHitBonus??held.hitBonus??0)+meleeRacial.hit+strength.hit,damageBonus:(held.magicDamageBonus??held.damageBonus??0)+meleeRacial.damage+strength.damage,weapon:{name:held.name,item:item.id,visual:main.item,melee:!!weapon,damageSM:weapon?.damageSM||'',damageL:weapon?.damageL||''},hp:{...unit.workshopDefinition.combat,fixed:copy.stats.hp},inventory:unit.inventory,loadoutPolicy:'fixed-imported-appearance',movement};
}
