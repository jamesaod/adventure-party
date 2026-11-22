import assert from 'node:assert/strict';import vm from 'node:vm';import fs from 'node:fs';
const ctx={game:{treeFallRevision:0},architecturalWalls:[],combatGpu:{streamSample:()=>({water:0}),waterMovementRevision:1},worldPointForHex:(x,y)=>({x,y}),isIndoorWorldPoint:()=>false,getUnitEffect:()=>null,key:(x,y)=>x+','+y,HEX_DIRS:[{x:1,y:0},{x:-1,y:0},{x:0,y:1},{x:0,y:-1},{x:1,y:-1},{x:-1,y:1}],treeFallEntries:()=>[],allUnits:()=>[],unitFootprintDefinition:()=>({rotates:false,offsets:[{x:0,y:0}]}),facingDirectionIndex:()=>0};vm.createContext(ctx);vm.runInContext(fs.readFileSync('js/combat-movement.js','utf8'),ctx);
ctx.unitFootprintDefinition=()=>({rotates:false,offsets:[{x:0,y:0}]});
const u={id:'test',x:0,y:0,heightInches:72,move:3,turnMoves:0};const h=72*.0254;
for(const [ratio,cost] of [[0,1],[.249,1],[.25,1.5],[.5,2],[.8,3],[1,Infinity]])assert.equal(ctx.combatWadingCost(h*ratio,h),cost);
ctx.combatGpu.streamSample=()=>({water:.49});assert.equal(ctx.combatWaterStepCost(u,u,{x:1,y:0}),1.5);assert.equal(ctx.combatWaterStepCost({...u,heightInches:36},u,{x:1,y:0}),2);assert.equal(ctx.combatWaterStepCost({...u,heightInches:144},u,{x:1,y:0}),1);
ctx.combatGpu.streamSample=x=>({water:x>.4&&x<.6?2:0});assert.equal(ctx.combatWaterStepCost(u,u,{x:1,y:0}),Infinity,'dry endpoints cannot cross deep channel');ctx.isIndoorWorldPoint=()=>true;assert.equal(ctx.combatWaterStepCost(u,u,{x:1,y:0}),1);ctx.isIndoorWorldPoint=()=>false;
ctx.combatGpu.streamSample=()=>({water:.49});ctx.unitTransitionBlocked=(u,a,b)=>Math.abs(b.x)>4||Math.abs(b.y)>4;const cells=ctx.combatReachableMovement(u);assert.equal(cells.get('2,0').steps,3);assert(!cells.has('3,0'));u.turnMoves=1.5;assert(ctx.combatReachableMovement(u).has('1,0'),'fractional remaining budget retained');assert(!ctx.combatReachableMovement(u).has('2,0'));
ctx.combatGpu.streamSample=x=>({water:x>0.4&&x<1.6?.95:0});const path=ctx.searchRotatingFootprintPath(u,u,{goal:p=>p.x===2&&p.y===0,maxSteps:6});assert(path.value);let cost=0;for(let i=1;i<path.path.length;i++)cost+=ctx.combatWaterStepCost(u,path.path[i-1],path.path[i]);assert(cost<=6);
console.log('PASS wading thresholds, small/large creatures, deep-channel blocking, indoor exclusion, fractional reachability and weighted paths');

// Exercise the registered production movement owners with fractional budgets.
const overrides=fs.readFileSync('js/r219-combat-presentation.js','utf8');
for(const service of ['animateEntitySteps','animateMobAlongPath'])for(const waterCost of [1.5,Infinity]){
 const noop=()=>{},unit={x:0,y:0,alive:true,controller:'mob',move:3,turnMoves:0};
 const c={game:{over:false},AdventurePartyCombatServices:{register(n,o,fn){this.fn=fn;}},combatWaterStepCost:()=>waterCost,prepareCombatWalkPath:(u,p)=>p,prepareCombatReactiveWalkStep:(u,p)=>p,createHiddenMobMovementSenseContext:()=>({}),mobMovementPresentationMode:()=> 'silent',unitTransitionBlocked:()=>false,performLeavingHexFreeAttacks:async(u,to,present)=>present?present():true,updateFacingForStep:noop,setUnitActionBanner:noop,getUnitEffect:()=>null,clearActivityDetectedFxForUnit:noop,maybeRecenterCamera:noop,centerCameraOn:noop,playMoveSound:noop,draw:noop,showActivityDetectedFx:noop,refreshTurnBanner:noop,resolvePersistentAreaMovementStep:async()=>({haltMovement:false}),maybeTriggerPlayerGuard:()=>false,triggerMobGuardsAgainst:async()=>{},sleep:async()=>{},r219AutomatedStepDelay:()=>0};
 vm.createContext(c);const start=overrides.indexOf(`AdventurePartyCombatServices.register('${service}'`),end=overrides.indexOf('\n});',start)+4;vm.runInContext(overrides.slice(start,end),c);let x=0;
 if(service==='animateEntitySteps')await c.AdventurePartyCombatServices.fn(unit,3,()=>({x:++x,y:0}));else await c.AdventurePartyCombatServices.fn(unit,[0,1,2,3].map(x=>({x,y:0})),3);
 assert.equal(unit.x,waterCost===1.5?2:0);assert.equal(unit.turnMoves,waterCost===1.5?3:0);
}
console.log('PASS active AI movement owners spend fractional costs and reject over-head water');

// Regression: AI movement points replenish each round, including friendly AI.
{
 const enemy={id:'orc',name:'Orc',alive:true,move:4,turnMoves:4},ally={id:'ally',name:'Ally',alive:true,move:4,turnMoves:3.5},player={id:'player',name:'Player',alive:true,type:'mage',move:6,turnMoves:6};
 const c={game:{round:0,player,allies:[ally],enemies:[enemy]},advanceFirFires(){},expireTimedUnitEffects(){},isPlayerControlledUnit:u=>u===player,rollInitiative:()=>[{id:'orc',roll:1}],getUnitById:()=>enemy,activeEnemies:()=>[enemy],ui:{roundLabel:{},initiativeLabel:{}},log(){}};
 vm.createContext(c);vm.runInContext(fs.readFileSync('js/combat-turn-flow.js','utf8'),c);c.beginTurn=()=>{};c.rollInitiative=()=>[{id:"orc",roll:1}];
 for(let round=1;round<=4;round++){c.startRound();assert.equal(c.game.round,round);for(const unit of [player,ally,enemy])assert.equal(unit.turnMoves,0,'all controllers reset');enemy.turnMoves=3;ally.turnMoves=3.5;player.turnMoves=6;}
}
console.log('PASS movement replenishes for hostile AI, allied AI and player over consecutive rounds');
