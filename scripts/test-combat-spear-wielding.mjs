import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {spearWielding,workshopSpearWielding} from '../js/spear-wielding.mjs';
import {ITEM_CATALOG} from '../js/item-catalog.mjs';
import {appearanceRecipeForMob} from '../js/mob-appearance.mjs';
import {newDraft,assignClip,ACTION_SLOTS,resolveAssignment} from '../js/mob-workshop-core.mjs';
import {createWorkshopAnimationSelector} from '../js/workshop-animation-runtime.mjs';
const main={slot:'weapon',equipped:true,catalogItemId:'spear-1',catalogWeaponId:'spear',appearanceId:'spear-1',startingLocation:'main-hand'};
const unit={alive:true,weaponCatalogId:'spear',inventory:[main]};
for(const id of ['spear','spear-1','spear-2']){assert.equal(ITEM_CATALOG[id].appearance.handsRequired,1);assert(ITEM_CATALOG[id].appearance.secondaryGrip);assert.equal(workshopSpearWielding({main:id,off:'none',shield:'none'}).handsRequired,2);assert.equal(workshopSpearWielding({main:id,off:'none',shield:'shield-orc'}).handsRequired,1);}
const d=newDraft();for(const profile of ['one-handed-thrust','two-handed-spear'])for(const suffix of ['','-idle','-move']){const id=profile+suffix;d.clips.push({id,duration:2});assignClip(d,id,{clipId:id,start:0,end:2,speed:1,mode:'animation',loop:false});}
assert(ACTION_SLOTS.some(([id])=>id==='throw-long-objects'));assert(!ACTION_SLOTS.some(([id])=>/^throw-long-objects-(idle|move)$/.test(id)));assignClip(d,'throw-long-objects',{clipId:'one-handed-thrust',start:0,end:2,speed:1,loop:false});assert.equal(resolveAssignment(d,'throw-long-objects').source,'throw-long-objects');
const select=createWorkshopAnimationSelector(d);
const classic=fs.readFileSync('js/combat-melee-actions.js','utf8'),start=classic.indexOf('function meleeDamageExpression('),end=classic.indexOf('async function resolveMeleeHit',start);
const sandbox={window:{adventurePartySpear:{wielding:spearWielding}},hillGiantWieldsTreeClub:()=>false,getWeaponCatalogEntry:()=>({damageSM:'1d6',damageL:'1d8'}),damageExpressionForSize:(e,t)=>t.large?e.damageL:e.damageSM};vm.createContext(sandbox);vm.runInContext(classic.slice(start,end),sandbox);
const verify=(hands,sm,l)=>{const mode=spearWielding(unit);assert.equal(mode.handsRequired,hands);assert.equal(sandbox.meleeDamageExpression(unit,{}),sm);assert.equal(sandbox.meleeDamageExpression(unit,{large:true}),l);const profile=hands===1?'one-handed-thrust':'two-handed-spear';assert.equal(appearanceRecipeForMob(unit).equipment.poseProfileId,profile);assert.equal(appearanceRecipeForMob(unit).equipment.handsRequired,hands);assert.equal(select(unit,'two-handed-spear',undefined,500).assignment.clipId,profile);assert.equal(select(unit,'idle',undefined,500).assignment.clipId,profile+'-idle');assert.equal(select(unit,'idle',.5,500).assignment.clipId,profile+'-move');};
verify(2,'1d8+1','2d6');
for(const off of [{slot:'shield'},{slot:'weapon',catalogItemId:'dagger',startingLocation:'off-hand'},{slot:'inventory',startingLocation:'off-hand'},{slot:'offhand'}]){unit.inventory.push({...off,equipped:true});verify(1,'1d6','1d8');unit.inventory.at(-1).equipped=false;verify(2,'1d8+1','2d6');unit.inventory.pop();}
unit.inventory.push({slot:'armor',equipped:true},{slot:'inventory',startingLocation:'packed',equipped:false});verify(2,'1d8+1','2d6');
assert.equal(spearWielding({inventory:[{slot:'weapon',equipped:true,catalogWeaponId:'trident'}]}),null);
const game=fs.readFileSync('js/adventure-party.js','utf8'),a=game.indexOf('function syncFighterEquipment(fighter){'),b=game.indexOf('async function toggleInventoryEquip(',a);
Object.assign(sandbox,{syncRepositoryMissileEquipment:()=>{},getMissileCatalogEntry:()=>null,getArmorCatalogEntry:()=>null,calculateArmorClass:()=>10});sandbox.window.adventurePartyArmorRules={inventoryMovement:()=>({baseMove:12,move:12})};vm.runInContext(game.slice(a,b),sandbox);sandbox.syncFighterEquipment(unit);assert.equal(unit.weaponDamageSM,'1d8+1');assert.equal(unit.weaponDamageL,'2d6');unit.inventory.push({slot:'shield',equipped:true});sandbox.syncFighterEquipment(unit);assert.equal(unit.weaponDamageSM,'1d6');assert.equal(unit.weaponDamageL,'1d8');
console.log('PASS spear damage through actual melee resolver and equipment sync, target size, shield/item/weapon off hands, empty hand, animation/appearance and Workshop grip');
