import assert from 'node:assert/strict';
import fs from 'node:fs';
import {nativeCombatDefinition} from './godot-combat-bridge.mjs';
import {racialWeaponBonuses} from '../js/racial-traits.mjs';
import {createWorkshopAnimationSelector} from '../js/workshop-animation-runtime.mjs';
const manifest=JSON.parse(fs.readFileSync('native/godot/generated/manifest.json'));
for(const id of ['wood-elf-archer','orc-warrior','wood-elf-mage']){
 const draft=JSON.parse(fs.readFileSync('data/mobs/'+id+'.workshop-unit.json')).draft;
 for(const visual of ['long-sword','composite-longbow','dagger','axe-1']){
  const d=structuredClone(draft);d.equipment.main=visual;
  const c=nativeCombatDefinition(d,[{slot:'main',item:visual}]);
  const held=c.inventory.find(i=>i.slot==='weapon'&&i.equipped);
  const melee=racialWeaponBonuses({raceId:d.raceId,weaponCatalogId:held.catalogWeaponId},'melee');
  assert.equal(c.attackBonus,(held.magicHitBonus??held.hitBonus??0)+melee.hit);
  assert.equal(c.damageBonus,(held.magicDamageBonus??held.damageBonus??0)+melee.damage);
  if(c.ranged){const bow=racialWeaponBonuses({raceId:d.raceId,missileCatalogId:held.catalogMissileWeaponId},'missile');assert.equal(c.ranged.damageBonus,bow.damage);}
 }
 const def=manifest.units.find(u=>u.id===id);if(!def)continue;
 const expected=[];
 for(const roll of [0,.499999,.5,.999999]){
  let calls=0;const select=createWorkshopAnimationSelector(draft,{random:()=>{calls++;return roll}});
  const actor={alive:false,deathPresentationStartedAt:100,inventory:[]};
  const first=select(actor,'death',undefined,200);
  const again=select(actor,'death',undefined,900);assert.equal(calls,1);assert.equal(first.assignment,again.assignment);
  const index=draft.assignments.death.indexOf(first.assignment);
  const key=def.deathVariants[index];assert(key);
  const compiled=def.assignments[key];
  for(const field of ['clipId','start','end','speed'])assert.equal(compiled[field],first.assignment[field]);
  actor.deathPresentationStartedAt=1000;select(actor,'death',undefined,1100);assert.equal(calls,2);
  expected.push({roll,key,index});
 }
 fs.writeFileSync('native/godot/generated/'+id+'-death-selection.json',JSON.stringify(expected));
}
for(const d of manifest.units.flatMap(u=>[u,...(u.loadouts||[]).map(o=>o.definition)])){
 for(const v of Object.values(d.weaponVariants))for(const eq of v.equipment)if(eq.flail)for(const key of d.deathVariants)assert(eq.flail.frames[key]?.length>1);
}
console.log('PASS original racial weapon matrix, retained death-event choices, exact saved assignments and per-variant flail frames');
