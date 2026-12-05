import fs from 'node:fs';import vm from 'node:vm';import assert from 'node:assert/strict';
const source=fs.readFileSync('js/adventure-party.js','utf8');
const start=source.indexOf('async function runQuickCommandPlayerTurn('),end=source.indexOf('function activateQuickCommand',start);
for(const id of ['player','friendly-orc','future-unit']){
 const unit={id,alive:true,x:0,y:0,type:'fighter'};let moves=0,sleeps=[];
 const noop=()=>{};
 const ctx={selectCombatAiWeapon:async()=>{},repositionElvenArcher:async()=>false,unitHasRangedWeaponInHand:()=>false,quickCommandGeneration:1,quickCommandUnitId:id,quickCommandRunning:false,game:{active:id,over:false},getUnitById:()=>unit,isQuickCommandUnit:()=>moves<3,isPlayerControlledUnit:()=>true,exitAimMode:noop,closeCharacterSheet:noop,combatActionPauseRemaining:()=>0,activeEnemies:()=>[],chooseQuickCommandTarget:()=>({target:{},path:[{x:unit.x,y:0},{x:unit.x+1,y:0}]}),tryPlayerMove:async(dx,dy,options)=>{assert.equal(options.continuous,true);unit.x+=dx;moves++;unit.walkPresentation={};unit.walkStepClock={};},sleep:async ms=>sleeps.push(ms),updateUi:noop,draw:noop};
 ctx.chooseCombatNavigationTarget=async()=>ctx.chooseQuickCommandTarget();
 vm.createContext(ctx);vm.runInContext(source.slice(start,end),ctx);await ctx.runQuickCommandPlayerTurn(1);
 assert.equal(moves,3);assert.deepEqual(sleeps,[],'production Quick Command must not pause between movement steps');assert.equal(unit.walkPresentation,undefined);assert.equal(unit.walkStepClock,undefined);assert.equal(ctx.quickCommandRunning,false);
}
console.log('PASS production Quick Command: Carl and friendly MOBs chain movement without sleeps and clean up');

// Execute the real movement rejection path, not a mocked successful animation.
const movement=fs.readFileSync('js/combat-movement.js','utf8');
const moveStart=movement.indexOf('async function tryPlayerMove('),moveEnd=movement.indexOf('function chooseFullMove(',moveStart);
for(const reason of ['water-budget','occupied','reaction']){
 const unit={id:'player',alive:true,x:3,y:0,type:'fighter',turnMoves:3.5,move:4,halfMove:2,fullMove:true};
 let selections=0,done=0;const noop=()=>{};
 const ctx={quickCommandGeneration:1,quickCommandUnitId:'player',quickCommandRunning:false,game:{active:'player',over:false},getUnitById:()=>unit,isQuickCommandUnit:()=>true,isPlayerControlledUnit:()=>true,
 selectCombatAiWeapon:async()=>{},repositionElvenArcher:async()=>false,unitHasRangedWeaponInHand:()=>false,exitAimMode:noop,closeCharacterSheet:noop,combatActionPauseRemaining:()=>0,activeEnemies:()=>[],
 chooseQuickCommandTarget:()=>{if(++selections>3)throw Error('Repeated rejected movement: browser starvation');return {target:{id:'orc'},path:[{x:3,y:0},{x:4,y:0}]};},
 activePlayerControlledUnit:()=>unit,sweepInProgress:false,mobGuardReactionInProgress:reason==='reaction',freeStrikeInProgress:false,isCombatActionPauseActive:()=>false,
 combatWaterStepCost:()=>1.5,hexDirectionIndexToward:()=>0,isWall:()=>false,architecturalWallBlocksStep:()=>false,enemyAtHex:()=>null,occupiedByAnyUnit:()=>reason==='occupied',unitTransitionBlocked:()=>false,log:noop,
 playerDone:()=>{done++;},updateUi:noop,draw:noop};
 ctx.chooseCombatNavigationTarget=async()=>ctx.chooseQuickCommandTarget();
 vm.createContext(ctx);vm.runInContext(movement.slice(moveStart,moveEnd),ctx);vm.runInContext(source.slice(start,end),ctx);
 await ctx.runQuickCommandPlayerTurn(1);assert.equal(selections,1,reason);assert.equal(done,1,reason);assert.equal(unit.x,3);assert.equal(ctx.quickCommandRunning,false);
}
console.log('PASS rejected water-budget, occupied and reaction moves end Quick turn once without a retry loop');
