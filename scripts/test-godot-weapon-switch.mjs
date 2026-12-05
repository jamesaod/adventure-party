import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
import {extractCombatFunction,readCombatFixture} from './combat-test-source.mjs';
import {autoEquipBestShield} from '../js/auto-shield.mjs';
const manifest=JSON.parse(fs.readFileSync('native/godot/generated/manifest.json'));
const source=readCombatFixture('js/adventure-party.js','utf8');
const variants=manifest.units.find(u=>u.id==='wood-elf-archer').weaponVariants;
const unit={inventory:structuredClone(variants['composite-longbow'].combat.inventory),ammo:17,shots_remaining:1,attacks_remaining:0,spent:2,hp:3};
let failed=false;
const ctx={game:{player:unit},persistentFighter:null,syncFighterEquipment:u=>autoEquipBestShield(u),applyFighterClassRules:()=>{},combatRenderingPanel:()=>({finish(){}}),markMobAppearanceDirty:async u=>{if(failed)u.appearanceLoadError='test failure';},updateUi(){},draw(){},document:{getElementById:()=>null,createElement:()=>({style:{},setAttribute(){},addEventListener(){},append(){}}),body:{append(){}}}};
vm.createContext(ctx);vm.runInContext(extractCombatFunction(source,'toggleInventoryEquip'),ctx);
for(const id of ['long-sword','composite-longbow','long-sword','composite-longbow']){
 await ctx.toggleInventoryEquip(unit.inventory.findIndex(i=>i.catalogItemId===id));
 assert.deepEqual(unit.inventory.map(i=>[i.catalogItemId,i.equipped]),variants[id].combat.inventory.map(i=>[i.catalogItemId,i.equipped]));
 assert.deepEqual([unit.ammo,unit.shots_remaining,unit.attacks_remaining,unit.spent,unit.hp],[17,1,0,2,3]);
}
failed=true;
await ctx.toggleInventoryEquip(unit.inventory.findIndex(i=>i.catalogItemId==='long-sword'));
assert.equal(unit.inventory.find(i=>i.slot==='weapon'&&i.equipped).catalogItemId,'composite-longbow');
assert.equal(unit.equipmentLoadPending,false);
console.log('PASS: actual original toggleInventoryEquip; exclusive weapons, automatic shield, unchanged action/ammo/HP state, failed-load rollback');
