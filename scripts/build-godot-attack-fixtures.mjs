import fs from 'node:fs';
import vm from 'node:vm';
import {readCombatFixture,extractCombatFunction} from './combat-test-source.mjs';
const source=readCombatFixture('js/adventure-party.js','utf8');
const ctx={getUnitEffect:(unit,id)=>unit?.effects?.includes(id),facingDirectionIndex:u=>u.facing,hexDirectionIndexToward:(_defender,attacker)=>attacker.direction,ATTACK_SECTOR_LABELS:['FRONT','FRONT-LEFT','REAR-LEFT','REAR','REAR-RIGHT','FRONT-RIGHT']};
vm.createContext(ctx);
for(const name of ['resolvePhysicalAttackD20','resolveMeleeAttackD20','resolveMissileAttackD20','attackPositionData','targetUsesLargeWeaponDamage','damageExpressionForSize','rollDiceExpression'])vm.runInContext(extractCombatFunction(source,name),ctx);
const hits=[];
for(let roll=1;roll<=20;roll++)for(const target of [-10,1,10,20,30])for(const modifier of [-25,-2,0,2,25])for(const effects of [[],['sleep'],['held-person'],['held-undead'],['blind']]){
 const expected=ctx.resolvePhysicalAttackD20(roll,target,modifier,{effects});
 for(const wrapper of ['resolveMeleeAttackD20','resolveMissileAttackD20'])if(JSON.stringify(ctx[wrapper](roll,target,modifier,{effects}))!==JSON.stringify(expected))throw Error('Browser wrapper divergence');
 hits.push({roll,target,modifier,effects,expected});
}
const sectors=[];
for(let facing=0;facing<6;facing++)for(let direction=0;direction<6;direction++)sectors.push({facing,direction,expected:ctx.attackPositionData({direction},{facing})});
const damage=[];
for(const entry of [null,{}, {damageSM:'1d6',damageL:'1d8'}, {damageSM:'2d4'}, {damageL:'1d10'}])for(const size of ['tiny','small','medium','large','huge','gargantuan','unknown'])damage.push({entry,size,expected:ctx.damageExpressionForSize(entry,{sizeCategory:size})});
const dice=[];
for(const expression of ['1d2','2d6+3','3D4-2','0d6+4',' 1d8 ','0','-3','2.5','nonsense','2d6 + 1',''])for(const fraction of [0,.5,.999]){
 const sides=[];ctx.d=n=>{sides.push(n);return 1+Math.floor(fraction*n);};
 dice.push({expression,fraction,expected:ctx.rollDiceExpression(expression),sides});
}
ctx.unitDistance=(a,b)=>b.distance;
vm.runInContext(extractCombatFunction(source,'longbowRangeBand'),ctx);
const ranges=[];
for(const increment of [0,1,6,7])for(const maximum of [0,10,18,100])for(let distance=1;distance<=24;distance++)ranges.push({distance,increment,maximum,expected:ctx.longbowRangeBand({missileRangeIncrementHexes:increment,missileMaxRangeHexes:maximum},{distance})});
const output='native/godot/generated/physical-attack-fixtures.json';
fs.writeFileSync(output,JSON.stringify({hits,sectors,damage,dice,ranges}));
console.log(`Generated physical rules: ${hits.length} hit cases, ${sectors.length} sectors, ${damage.length} size selections, ${dice.length} dice cases from browser functions`);
