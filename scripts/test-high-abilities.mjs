import assert from 'node:assert/strict';
import {constitutionAdjustments as con,charismaAdjustments as cha,wisdomAdjustments as wis} from './godotjs-battlefield/ability_rules.mjs';
import {generateMobRules,constitutionMinimumHitDie,conHpAdjustment,nonWarriorConHpAdjustment,clericWisdomBonusSlots} from '../js/mob-class-rules.mjs';
for(let s=1;s<=25;s++){assert.equal(con(s).warriorHp,conHpAdjustment(s));assert.equal(con(s).otherHp,nonWarriorConHpAdjustment(s));assert.ok(Number.isFinite(cha(s).reaction));}
assert.deepEqual([19,20,21,22,23,24,25].map(s=>con(s).regenerationMinutes),[0,60,50,40,30,20,10]);
assert.deepEqual([19,20,21,22,23,24,25].map(s=>con(s).warriorHp),[5,5,6,6,6,7,7]);
assert.deepEqual([19,20,21,22,23,24,25].map(s=>con(s).poisonSave),[1,1,2,2,3,3,4]);
assert.deepEqual(clericWisdomBonusSlots(19),[3,2,2,1,0,0,0]);
assert.deepEqual(clericWisdomBonusSlots(25),[4,3,3,3,3,3,1]);
assert.equal(wis(25).mentalSave,4);assert.equal(wis(12).spellFailure,5);assert.equal(wis(13).spellFailure,0);
assert.ok(wis(25).immunities.includes('charm person'));assert.ok(wis(25).immunities.includes('death spell'));
assert.deepEqual(cha(25),{henchmen:50,loyalty:20,reaction:14});
console.log('HIGH_ABILITIES_PASS: Constitution 1-25, regeneration intervals, Wisdom cumulative slots/immunities, Charisma');

assert.deepEqual([19,20,21,22,23,24,25].map(constitutionMinimumHitDie),[1,2,3,3,4,4,4]);

const template={character:{abilities:{con:25,int:10,wis:10},rules:{classRules:'class',hitDice:'1d8',hpMode:'rolled'}},mob:{species:'orc'}};
assert.equal(generateMobRules(template,{classId:'fighter',level:1},()=>0).hp,11);
assert.equal(generateMobRules(template,{classId:'mage',level:1},()=>0).hp,6);
template.character.rules.overrideHp=true;template.character.rules.hpMode='fixed';template.character.rules.maxHp=42;
assert.equal(generateMobRules(template,{classId:'fighter',level:1},()=>0).hp,42);
console.log('HIGH_HP_PASS: minimum die before class bonus; authored fixed HP preserved');
