import fs from 'node:fs';
import vm from 'node:vm';
import {readCombatFixture,extractCombatFunction} from './combat-test-source.mjs';
const source=readCombatFixture('js/adventure-party.js','utf8');
const dirs=[{x:1,y:0},{x:1,y:-1},{x:0,y:-1},{x:-1,y:0},{x:-1,y:1},{x:0,y:1}];
const field=JSON.parse(fs.readFileSync('native/godot/data/movement-field.json'));
function oracle(map,units){
 const ctx={HEX_DIRS:dirs,key:(x,y)=>`${x},${y}`,inside:(x,y)=>Math.max(Math.abs(x),Math.abs(y),Math.abs(x+y))<=map.radius,isWall:(x,y)=>map.blocked.includes(`${x},${y}`),isFirBlockedHex:()=>false,occupiedHexesAt:(u,x,y)=>[{x,y}],occupiedHexes:u=>[{x:u.x,y:u.y}],unitFootprintDefinition:()=>({rotates:false}),facingDirectionIndex:()=>0,hexDirectionIndexToward:()=>0,occupiedByAnyUnit:(x,y,id)=>units.some(u=>u.id!==id&&u.x===x&&u.y===y&&u.alive!==false&&!u.fled),architecturalWallBlocksStep:(a,b)=>map.edges.includes(`${a.x},${a.y}:${b.x},${b.y}`)||map.edges.includes(`${b.x},${b.y}:${a.x},${a.y}`),oakDebrisBlocksStep:()=>false,combatWaterQueryCache:null,combatWaterRevision:()=>0,game:{treeFallRevision:0},treeFallEntries:()=>[],oakDebrisSettled:()=>false,allUnits:()=>units,architecturalWalls:[],getUnitEffect:()=>null,worldPointForHex:(x,y)=>({x,y}),isIndoorWorldPoint:()=>false,combatGpu:{streamSample:(x,y)=>({water:map.depths[`${ctx.roundedMovementHex({x,y}).x},${ctx.roundedMovementHex({x,y}).y}`]||0})}};
 vm.createContext(ctx);
 for(const name of ['hexDistance','axialDisk','roundedMovementHex','combatWadingHeight','combatWadingCost','computeCombatWaterStepCost','combatWaterStepCost','canUnitStandAt','canUnitRotateAt','unitTransitionBlocked','combatReachableMovement','deployConfiguredCombatMobs'])vm.runInContext(extractCombatFunction(source,name),ctx);
 return ctx;
}
const fixtures=[];
for(const [name,start,height,move,spent] of [['dry',[-8,0],1.85,6,0],['water',[-4,0],1.85,6,0],['deep',[-4,0],.75,6,0],['spent',[-4,0],1.85,6,4.5],['zero',[-8,0],1.85,6,6]]){
 const units=[{id:'a',x:start[0],y:start[1],height,heightInches:height/.0254,move,spent,turnMoves:spent,alive:true},{id:'b',x:start[0]+1,y:start[1]-1,alive:true}];
 const ctx=oracle(field,units),cells=ctx.combatReachableMovement(units[0]);
 const expected=[...cells].map(([key,n])=>{const path=[];for(let c=n;c;c=c.parent){path.unshift([c.x,c.y]);if(path.length>100)throw Error('cycle');}return {key,cost:n.steps,path};});
 fixtures.push({name,units,expected});
}
const deployments=[];
for(const counts of [[2,2],[3,5],[24,24]]){
 const roster=counts.map((count,i)=>({count,type:i?'orc-warrior':'wood-elf-archer',faction:i?'hostile':'friendly'}));
 const ctx=oracle(field,[]);ctx.readCombatMobRoster=()=>roster;ctx.makeStudioTestMob=(type)=>({type});
 const result=ctx.deployConfiguredCombatMobs('grass',{x:-8,y:0},{autonomous:true});
 deployments.push({counts,positions:[...result.allies,...result.enemies].map(u=>[u.x,u.y])});
}
const out='native/godot/generated/';fs.writeFileSync(out+'movement-field.json',JSON.stringify(field));fs.writeFileSync(out+'movement-fixtures.json',JSON.stringify({fixtures,deployments,thresholds:[0,.2499,.25,.4999,.5,.7999,.8,.9999,1,1.1].map(ratio=>({ratio,cost:oracle(field,[]).combatWadingCost(ratio*2,2)}))}));console.log('Generated 5 movement and 3 deployment fixtures from production browser functions');

const initiative=[];
for(const units of [[{id:'b',alive:true},{id:'a',alive:true},{id:'c',alive:true}],[{id:'a',alive:false},{id:'b',alive:true,fled:true},{id:'c',alive:true}],[{id:'a',alive:false}]])for(const dice of [[5,5,5,5,5,5],[8,3,2,9,2,1]]){
 const tape=[...dice],ctx={allUnits:()=>units,game:{session:{}},d:()=>tape.shift()};vm.createContext(ctx);vm.runInContext(extractCombatFunction(source,'rollUnitInitiative'),ctx);initiative.push({units,dice,expected:ctx.rollUnitInitiative()});
}
fs.writeFileSync(out+'initiative-fixtures.json',JSON.stringify(initiative));
