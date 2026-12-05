import assert from 'node:assert/strict';
import fs from 'node:fs';
import {characteristicRules} from './godotjs-battlefield/characteristic_rules.mjs';
import {strengthMods} from './godotjs-battlefield/ability_rules.mjs';
import {classProgression} from '../js/mob-class-rules.mjs';
import {nativeCombatDefinition} from './godot-combat-bridge.mjs';
const original=JSON.parse(fs.readFileSync('data/mobs/orc-warrior.workshop-unit.json')).draft;
for(const id of ['fighter','ranger','mage','cleric','thief'])for(let level=1;level<=20;level++){
 const d=structuredClone(original);d.templateType='character';d.classes=[{id,level}];const r=characteristicRules(d),p=classProgression(id,level,d.stats);assert.equal(r.draft.stats.thaco,p.thaco);assert.equal(r.draft.creature.combat.saveSpell,p.saves.spell);
}
for(const [percent,hit,damage] of [[0,1,2],[1,1,3],[50,1,3],[51,2,3],[75,2,3],[76,2,4],[90,2,4],[91,2,5],[99,2,5],[100,3,6]])assert.deepEqual(strengthMods(18,percent),{hit,damage});
const d=structuredClone(original);d.characteristicRules={exceptionalStrength:100,modifiers:{str:8,dex:8}};const r=characteristicRules(d);assert.equal(r.strength.damage,6);assert.equal(r.dex.defensive,-4);assert.equal(d.stats.str,10);
const c=nativeCombatDefinition(d,[{slot:'main',item:'axe-1'}]);assert.equal(c.attackBonus,3);assert.equal(c.damageBonus,6);assert.equal(c.dexDefense,-4);
const again=nativeCombatDefinition(d,[{slot:'main',item:'axe-1'}]);assert.equal(again.attackBonus,c.attackBonus);assert.equal(d.stats.str,10);
d.characteristicRules.modifiers.str=9;assert.equal(characteristicRules(d).strength.damage,7);
console.log('PASS original class progression parity, percentile boundaries, native attack/defense integration, nonmutation and no repeated bonus accumulation');

for(const [i,pair] of [[3,7],[3,8],[4,9],[4,10],[5,11],[6,12],[7,14]].entries())assert.deepEqual(strengthMods(19+i,100),{hit:pair[0],damage:pair[1]});
assert.deepEqual(strengthMods(1),{hit:-5,damage:-4});assert.deepEqual(strengthMods(2),{hit:-3,damage:-2});
for(const score of [3,18,19,20,21,22,23,24,25]){const x=structuredClone(original);for(const k of ['str','dex','con','int','wis','cha'])x.stats[k]=score;const y=characteristicRules(x);for(const k of ['str','dex','con','int','wis','cha'])assert.equal(y.draft.stats[k],score);assert(Number.isFinite(y.dex.missile));}
console.log('PASS all six scores retain 3–25; exact Strength 19–25 bonuses and reduced Strength 1/2');
