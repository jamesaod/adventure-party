import assert from 'node:assert/strict';
import fs from 'node:fs';
import {nativeLoadoutDrafts} from './native-loadouts.mjs';
import {nativeWorkshopIssues,nativeWorkshopLimitations} from './native-workshop-project.mjs';
import {sampleWeaponLoadout} from '../js/workshop-weapon-loadouts.mjs';
const draft=JSON.parse(fs.readFileSync('data/mobs/orc-warrior.workshop-unit.json')).draft;
const before=JSON.stringify(draft),options=nativeLoadoutDrafts(draft);
assert.equal(JSON.stringify(draft),before);assert.deepEqual(options.map(o=>o.weight),[50,50]);
for(const roll of [0,.499999,.5,.999999]){
 const i=roll<.5?0:1;assert.deepEqual(options[i].draft.inventoryItems,sampleWeaponLoadout(draft,()=>roll).inventory);
}
const invalid=structuredClone(draft);invalid.weaponLoadouts.options[0].weight=49;
assert(nativeWorkshopIssues(invalid).length);assert(nativeWorkshopLimitations(draft).some(s=>s.includes('morale')));
assert.deepEqual(nativeWorkshopIssues(draft),[]);
const manifest=JSON.parse(fs.readFileSync('native/godot/generated/manifest.json'));
const orc=manifest.units.find(u=>u.id==='orc-warrior');assert.equal(orc.loadouts.length,2);
for(const [i,option] of orc.loadouts.entries()){
 const d=option.definition;assert.equal(d.combat.ac,5);assert.equal(d.combat.shieldBonus,1);
 assert(d.equipment.some(e=>e.slot==='shield'&&e.item==='shield-orc'));
 assert.equal(d.combat.weapon.visual,i===0?'flail':'axe-1');
 assert.equal(d.combat.actionSlots.attack,i===0?'flail':'one-handed-shield');
 assert(d.assignments[d.combat.actionSlots.attack]);
 if(i===0)assert(d.equipment.find(e=>e.slot==='main').flail.frames.flail.length>1);
}
console.log('PASS source loadout boundaries, immutability, invalid weights, readiness and compiled shield/action/flail parity');
