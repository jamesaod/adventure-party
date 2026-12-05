import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {ITEM_CATALOG} from '../js/item-catalog.mjs';
import {studioWeapon,normalizeEquipment} from '../js/studio-equipment.mjs';
import {EQUIPMENT_REPRESENTATION_UPGRADES,upgradeEquipmentRepresentations} from '../js/equipment-representation-upgrades.mjs';
import {savedFit,fitKey} from '../js/mob-workshop-fit-store.mjs';
import {createWorkshopRepositoryMob} from '../js/workshop-repository-mob.mjs';
for(const [id,target] of Object.entries(EQUIPMENT_REPRESENTATION_UPGRADES)){
 const item=ITEM_CATALOG[id],replacement=ITEM_CATALOG[target],preset=studioWeapon(item.appearance.studioId);
 assert.equal(item.id,id);assert.equal(item.appearance.asset,replacement.appearance.asset);assert.equal(preset.file,replacement.appearance.asset);
 assert.equal(createHash('sha256').update(fs.readFileSync(preset.file)).digest('hex'),replacement.appearance.runtimeAsset.sha256);
 const old={rightHand:preset.id,presetRevision:100,position:[8,8,8],rotation:[9,9,9],sizePercent:250};
 const fit=normalizeEquipment(old);assert.equal(fit.presetRevision,101);assert.deepEqual(fit.position,preset.position);
 assert.deepEqual(normalizeEquipment({...fit,position:[.1,.2,.3]}).position,[.1,.2,.3],'New saved fits survive');
}
const before=structuredClone(ITEM_CATALOG),rules=JSON.stringify(Object.values(before).map(i=>[i.id,i.name,i.rules]));upgradeEquipmentRepresentations(before);assert.equal(JSON.stringify(Object.values(before).map(i=>[i.id,i.name,i.rules])),rules);
assert.equal(ITEM_CATALOG['hand-axe'].rules.damageSM,'1d6');assert.equal(ITEM_CATALOG['hand-axe'].rules.damageL,'1d4');assert.equal(ITEM_CATALOG['flaming-sword-5'].rules.magicHitBonus,5);assert(ITEM_CATALOG['flaming-sword-5'].appearance.flameSpan);
const pack=JSON.parse(fs.readFileSync('data/mobs/orc-warrior.workshop-unit.json'));
// Exercise legacy inventory aliases even after the authored Orc switches to axe-1.
pack.draft.weaponLoadouts=JSON.parse(JSON.stringify(pack.draft.weaponLoadouts).replaceAll('axe-1','hand-axe'));
const repo=createWorkshopRepositoryMob(pack),unit=repo.apply({id:'upgrade-test'},()=>.9),recipe=repo.recipe(unit);
assert(unit.inventory.some(i=>i.catalogItemId==='hand-axe'&&i.equipped));assert.equal(studioWeapon(recipe.renderSettings.equipment.rightHand).file,ITEM_CATALOG['axe-1'].appearance.asset);
for(const id of ['two-handed-battle-axe','mace','recurve-bow','composite-longbow'])assert.equal(ITEM_CATALOG[id].appearance.representationSourceId,undefined,'Do not replace distinct equipment types');
console.log('PASS all 1.0 representation aliases/assets, retained stats and IDs, one-time fit migration, saved-fit preservation and real Orc axe combat recipe');

const authored=pack.draft.equipment.fitsByItem[fitKey(pack.draft,'main','axe-1')];
const combatFit=normalizeEquipment(recipe.renderSettings.equipment);
assert.equal(combatFit.sizePercent,authored.sizePercent);
assert.deepEqual(combatFit.position,authored.position);
assert.deepEqual(combatFit.rotation,authored.rotation);
assert.equal(combatFit.rightHand,'hand-axe');
const draft=structuredClone(pack.draft),snapshot=JSON.stringify(draft);
assert.deepEqual(savedFit(draft,'main','hand-axe').position,authored.position);
assert.equal(JSON.stringify(draft),snapshot,'Resolving upgraded fits must not rewrite authored data');
draft.equipment.fitsByItem[fitKey(draft,'main','hand-axe')]={...combatFit,position:[1,2,3]};
assert.deepEqual(savedFit(draft,'main','hand-axe').position,[1,2,3],'A current explicit alias fit wins');
console.log('PASS resized Orc axe fit reaches normalized combat equipment; current alias overrides survive');
