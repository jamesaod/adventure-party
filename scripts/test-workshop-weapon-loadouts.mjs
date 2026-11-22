import assert from 'node:assert/strict';
import {newDraft,validateDraft,readiness,assignClip} from '../js/mob-workshop-core.mjs';
import {normalizeWeaponLoadouts,sampleWeaponLoadout} from '../js/workshop-weapon-loadouts.mjs';
import {creatureIssues,instantiateCreature} from '../js/mob-workshop-creature.mjs';
import {instantiateWorkshopCombat} from '../js/workshop-combat-contract.mjs';
import {createWorkshopUnit} from '../js/workshop-unit-package.mjs';
import {createWorkshopRepositoryMob} from '../js/workshop-repository-mob.mjs';
const d=newDraft();validateDraft(d);
const item=(id,location='back',quantity=1)=>({id,location,quantity});
d.inventoryItems=[item('dagger')];
d.weaponLoadouts={enabled:true,options:[
 {label:'Sword and shield',weight:25,items:[item('short-sword','main-hand'),item('shield-orc','off-hand')]},
 {label:'Spear and reserve sword',weight:75,items:[item('spear','main-hand'),item('short-sword')]}
]};
assert.deepEqual(creatureIssues(d).errors,[]);
const before=structuredClone(d);
assert.equal(sampleWeaponLoadout(d,()=>0).label,'Sword and shield');
assert.equal(sampleWeaponLoadout(d,()=>.249999).label,'Sword and shield');
assert.equal(sampleWeaponLoadout(d,()=>.25).label,'Spear and reserve sword');
assert.equal(sampleWeaponLoadout(d,()=>.999999).inventory.length,3);
assert.throws(()=>sampleWeaponLoadout(d,()=>1),/Random/);
const a=instantiateWorkshopCombat(d,{id:'a',random:()=>0});
const b=instantiateWorkshopCombat(d,{id:'b',random:()=>.9});
assert.equal(a.weaponLoadout,'Sword and shield');assert.equal(b.weaponLoadout,'Spear and reserve sword');
assert(a.ac<b.ac,'Selected shield must affect AC');
assert(a.inventory.some(i=>i.catalogItemId==='short-sword'&&i.equipped));
assert(b.inventory.some(i=>i.catalogItemId==='spear'&&i.equipped));
assert(b.inventory.some(i=>i.catalogItemId==='short-sword'&&!i.equipped));
assert(a.inventory.some(i=>i.catalogItemId==='dagger'&&!i.equipped));
a.inventory[0].qty=99;assert.equal(d.inventoryItems[0].quantity,1);assert.deepEqual(d,before);
assert.equal(instantiateCreature(d,{id:'sample',random:()=>0}).weaponLoadout,'Sword and shield');
const invalid=structuredClone(d);invalid.weaponLoadouts.options[1].items[0].id='longbow';invalid.weaponLoadouts.options[1].items.push(item('shield-orc','off-hand'));
assert(creatureIssues(invalid).errors.some(e=>e.includes('Multiple items')));
invalid.weaponLoadouts.options[1].weight=70;validateDraft(invalid);
assert.equal(readiness(invalid).find(c=>c.label==='Weapon loadout probabilities total 100%').ok,false);
assert.throws(()=>sampleWeaponLoadout(invalid),/total 100/);
invalid.weaponLoadouts.options[1].weight=80;assert.throws(()=>validateDraft(invalid),/exceed 100/);
assert.throws(()=>normalizeWeaponLoadouts({enabled:true,options:[{label:'Bad',weight:100,items:[item('missing-item')]}]}),/catalog/);
const fixed=newDraft();fixed.inventoryItems=[item('dagger')];assert.deepEqual(sampleWeaponLoadout(fixed,()=>{throw Error('Fixed inventory must not roll');}).inventory,fixed.inventoryItems);
const empty={...fixed,weaponLoadouts:{enabled:true,options:[{label:'No extras',weight:100,items:[]}]}};assert.deepEqual(sampleWeaponLoadout(empty,()=>0).inventory,fixed.inventoryItems);
// Exercise the same package and recipe boundary used by published battlefield MOBs.
d.model={file:'fixture.glb'};d.checks={ground:true,equipment:true};
d.clips=[{id:'clip',name:'Fixture',duration:2,data:{duration:2,tracks:[{name:'hips.quaternion',type:'quaternion',times:[0,2],values:[0,0,0,1,0,0,0,1]}]}}];
for(const slot of ['idle','move','one-handed-swing','death'])assignClip(d,slot,{clipId:'clip',start:0,end:2,speed:1,loop:false});
const hash='a'.repeat(64),pack=createWorkshopUnit({draft:d,files:{'model.bin':new ArrayBuffer(1)}},{id:'loadout-fixture',modelFile:`assets/workshop-units/loadout-fixture/${hash}.glb`,sha256:hash});
const adapter=createWorkshopRepositoryMob(JSON.parse(JSON.stringify(pack))),unit=adapter.apply({id:'spawn'},()=>.9);
assert.equal(adapter.recipe(unit).renderSettings.equipment.rightHand,'spear');
assert.deepEqual(adapter.template.draft.weaponLoadouts,d.weaponLoadouts);
console.log('PASS weighted weapon combinations: boundaries, guaranteed items, hand conflicts, totals, legacy defaults, per-instance AC/equipment, package persistence and battlefield recipe.');

// A table can be valid by itself but conflict with guaranteed held inventory.
const conflict=newDraft();
conflict.inventoryItems=[item('hand-axe','main-hand'),item('shield-orc','off-hand')];
conflict.weaponLoadouts={enabled:true,options:[{label:'Flail option',weight:100,items:[item('flail','main-hand'),item('shield-orc','off-hand')]}]};
const conflictErrors=creatureIssues(conflict).errors;
assert(conflictErrors.some(e=>e.includes('Hand Axe')&&e.includes('1.0 Flail')&&e.includes('In Inventory')));
conflict.inventoryItems.forEach(i=>i.location='inventory');
assert.deepEqual(creatureIssues(conflict).errors,[]);
