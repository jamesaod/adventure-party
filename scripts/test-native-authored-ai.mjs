import {creatureDefaults} from '../js/mob-workshop-creature.mjs';
import {nativeCombatDefinition} from './godot-combat-bridge.mjs';
import fs from 'node:fs';import vm from 'node:vm';import assert from 'node:assert/strict';
import {readCombatFixture,extractCombatFunction} from './combat-test-source.mjs';
const source=readCombatFixture('js/adventure-party.js','utf8');
const hazard=fs.readFileSync('js/r220-mob-hazard-awareness.js','utf8');
const distance=(a,b)=>Math.max(Math.abs(a.x-b.x),Math.abs(a.y-b.y),Math.abs(a.x-b.x+a.y-b.y));
const dirs=[{x:1,y:0},{x:1,y:-1},{x:0,y:-1},{x:-1,y:0},{x:-1,y:1},{x:0,y:1}];
const result={memory:[],archers:[]};
const c={Math,Map,Set,r220MobIntelligenceScore:u=>u.intelligence};vm.createContext(c);
vm.runInContext(extractCombatFunction(hazard,'r220TargetMemoryLifetime'),c);
for(let intelligence=0;intelligence<=25;intelligence++)result.memory.push({intelligence,lifetime:c.r220TargetMemoryLifetime({intelligence})});
for(const test of [{name:'retreat-short',target:[2,0]},{name:'hold-medium',target:[9,0]},{name:'approach-long',target:[16,0]},{name:'blocked',target:[2,0],blocked:dirs.map(d=>[d.x,d.y])},{name:'water-cost',target:[2,0],water:true}]){
 const target={id:'enemy',alive:true,x:test.target[0],y:test.target[1],bow:false};
 const unit={id:'elf',alive:true,x:0,y:0,move:9,turnMoves:0,missileRangeIncrementHexes:7,missileMaxRangeHexes:21};
 const blocked=new Set((test.blocked||[]).map(p=>p.join(',')));
 const context={Math,Map,Set,HEX_DIRS:dirs,key:(x,y)=>x+','+y,inside:(x,y)=>distance({x,y},{x:0,y:0})<=17,
 unitTransitionBlocked:(u,a,b)=>blocked.has(b.x+','+b.y)||(b.x===target.x&&b.y===target.y),
 rangedAiOpponents:()=>[target],unitVisibleToObserver:()=>true,rangedAiSourceEntity:(u,p)=>({...u,...p}),unitDistance:distance,
 unitHasRangedWeaponInHand:u=>u.bow,getUnitEffect:()=>null,rangedAiCanAttackFrom:(u,p,t)=>distance(p,t)<=21,
 unitCanMakeLeavingHexFreeAttack:(e,u)=>distance(e,u)<=1,
 leavingHexFreeAttackers:(u,p)=>distance(target,u)<=1&&distance(target,p)>1?[target]:[],r220MobHazardCostAt:()=>0,
 combatWaterStepCost:(u,a,b)=>test.water&&(a.x===-1||b.x===-1)?1.5:1};
 vm.createContext(context);vm.runInContext(extractCombatFunction(fs.readFileSync('js/combat-elven-archer-ai.js','utf8'),'elvenArcherPositionPlan'),context);
 const plan=context.elvenArcherPositionPlan(unit);
 result.archers.push({...test,path:plan?.path.map(p=>[p.x,p.y])||[[0,0]],score:plan?.score??null});
}
result.navigation=[];
for(const test of [{name:'wall-detour',blocked:[[2,-1],[2,0],[2,1]],target:[5,0]}, {name:'unreachable',blocked:dirs.map(d=>[d.x,d.y]),target:[5,0]}, {name:'reaction-detour',blocked:[],target:[5,0],threat:[-1,0]}]){
 const target={x:test.target[0],y:test.target[1]},start={x:0,y:0},blocked=new Set(test.blocked.map(p=>p.join(',')));
 const env={Math,Map,Set,HEX_DIRS:dirs,key:(x,y)=>x+','+y,inside:(x,y)=>distance({x,y},start)<=17,
 unitTransitionBlocked:(u,a,b)=>blocked.has(b.x+','+b.y)||(b.x===target.x&&b.y===target.y)||(test.threat&&b.x===test.threat[0]&&b.y===test.threat[1]),
 combatWaterStepCost:()=>1,r220MobStepCost:(u,b,a)=>1+(test.threat&&distance(a,{x:test.threat[0],y:test.threat[1]})<=1&&distance(b,{x:test.threat[0],y:test.threat[1]})>1?1000:0)};
 vm.createContext(env);for(const name of ['r220ReconstructPath','r220WeightedPathSearch'])vm.runInContext(extractCombatFunction(hazard,name),env);
 const found=env.r220WeightedPathSearch(start,start,{goalTest:p=>distance(p,target)===1,heuristic:p=>Math.max(0,distance(p,target)-1)});
 result.navigation.push({...test,path:found?.path.map(p=>[p.x,p.y])||[]});
}
const manifest=JSON.parse(fs.readFileSync('native/godot/generated/manifest.json'));
for(const id of ['wood-elf-archer','orc-warrior']){
 const saved=JSON.parse(fs.readFileSync(`data/mobs/${id}.workshop-unit.json`)).draft;
 const compiled=manifest.units.find(u=>u.id===id);
 for(const d of [compiled,...(compiled.loadouts||[]).map(o=>o.definition)]){
  for(const combat of [d.combat,...Object.values(d.weaponVariants||{}).map(v=>v.combat)]){
   assert.deepEqual(combat.behavior,saved.creature.behavior);assert.equal(combat.morale,saved.stats.morale);assert.equal(combat.intelligence,saved.stats.int);
  }
 }
}
for(const id of ['wood-elf-mage','wood-elf-archer','orc-warrior']){
 const published=JSON.parse(fs.readFileSync(`data/mobs/${id}.workshop-unit.json`)).draft;
 const drafts=[published],directory=`C:/Users/james/AppData/Roaming/AdventureParty-GodotJS-Development/workshop-library/${id}`;
 if(fs.existsSync(directory+'/head.json')){const head=JSON.parse(fs.readFileSync(directory+'/head.json'));drafts.push(JSON.parse(fs.readFileSync(directory+'/revisions/'+head.revision+'.json')).draft);}
 for(const draft of drafts){const combat=nativeCombatDefinition(draft,[{slot:'main',item:draft.equipment.main}]);assert.deepEqual(combat.behavior,{...creatureDefaults().behavior,...draft.creature.behavior});assert.equal(combat.morale,draft.stats.morale);}
}
fs.writeFileSync('native/godot/generated/authored-ai-fixtures.json' ,JSON.stringify(result,null,2)+'\n');
console.log('PASS original browser archer/memory fixtures and saved metadata for all loadouts/weapon variants');
