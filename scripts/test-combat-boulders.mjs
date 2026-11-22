import assert from 'node:assert/strict';
import vm from 'node:vm';
import {readFileSync} from 'node:fs';
import {boulderRange,boulderScatter,boulderSaveDamage,boulderRollCells} from '../js/combat-boulder-rules.mjs';
const dirs=[{x:1,y:0},{x:1,y:-1},{x:0,y:-1},{x:-1,y:0},{x:-1,y:1},{x:0,y:1}];
for(const [distance,penalty]of [[1,0],[3,0],[4,-2],[6,-2],[7,-5],[10,-5],[11,null]])assert.equal(boulderRange(distance).penalty,penalty);
assert.equal(boulderSaveDamage(15,false),7);assert.equal(boulderSaveDamage(15,true),0);
for(let i=0;i<6;i++)assert.deepEqual(boulderScatter({x:0,y:0},dirs,()=>true,()=>i/6),dirs[i]);
assert.deepEqual(boulderRollCells({x:0,y:0},{x:3,y:0},dirs),[{x:4,y:0},{x:5,y:0}]);
const source=readFileSync(new URL('../js/combat-boulders.js',import.meta.url),'utf8');
const actor={id:'giant',repositoryMobId:'hill-giant',treeHauler:{stage:'seek'},alive:true},rock={id:'rock',x:1,y:0,state:'ground'};
let picked=0,ends=0;
const c={console,game:{active:actor.id,boulders:[rock],testTrees:[{x:5,y:0}]},hexDistance:(a,b)=>Math.abs((a.x||0)-b.x)+Math.abs((a.y||0)-b.y),treeFallFor:()=>null,searchRotatingFootprintPath:()=>({value:true,path:[]}),setUnitActionBanner(){},animateMobAlongPath:async()=>{},treeHaulerCurrent:()=>true,endTurn(){ends++;}};
vm.createContext(c);vm.runInContext(source,c);c.boulderPickup=async()=>{picked++;};
await c.giantBoulderTurn(actor);assert.equal(picked,1);assert.equal(ends,1);assert.equal(rock.reservedBy,undefined);
c.game.testTrees=[{x:0,y:0}];assert.equal(await c.giantBoulderTurn(actor),false);assert.equal(picked,1,'Closer tree keeps the tree objective');
const victim={id:'v',alive:true,hp:20,name:'Victim'};
Object.assign(c,{combatBoulderRules:{boulderSaveDamage},d:()=>1,breathSaveTargetForUnit:()=>10,log(){},window:{},onUnitDamaged(){},flashAttack(){},updateUi(){}});
// lexical owner rules are populated by prepare in production; configure explicitly in fixture.
vm.runInContext('combatBoulderRules={boulderSaveDamage:(n,s)=>s?0:Math.floor(n/2)}',c);
c.damageByBoulder(actor,victim,15,true);assert.equal(victim.hp,13);
c.d=()=>20;c.damageByBoulder(actor,victim,15,true);assert.equal(victim.hp,13);
console.log('PASS boulder bands, adjacent scatter, two-hex continuation, half damage/breath avoidance, closest resource and reservation release');

// Resolve complete production throw actions with deterministic dice and obstacles.
const target={id:'target',name:'Target',x:3,y:0,hp:100,alive:true},unit={...actor,x:0,y:0,name:'Giant',thaco:10,stats:{dex:10},treeActionDurations:{Boulder_Throw:1}};
Object.assign(c,{HEX_W:64,performance:{now:()=>100},combatEffectDuration:n=>n,unitDistance:(a,b)=>Math.abs(a.x-b.x),dexterityAdjustments:()=>({missile:0}),attackEffectModifier:()=>0,effectiveArmorClassForAttack:()=>5,HEX_DIRS:dirs,inside:()=>true,isWall:()=>false,faceEntityToward(){},breakInvisibility(){},presentCombatFrame:async()=>{},worldPointForHex:(x,y)=>({x,y}),architecturalWallBlocksWorldLine:()=>false,combatReachableMovement:{},allUnits:()=>[unit,target],occupiedHexes:u=>[u],combatGpu:{stampBoulderGround(){}},isFirBlockedHex:()=>false});
vm.runInContext('combatBoulderRules={boulderRange:(d)=>({band:"SHORT",penalty:0}),boulderSaveDamage:(n,s)=>s?0:Math.floor(n/2),boulderScatter:t=>({x:t.x,y:t.y+1}),boulderRollCells:(o,t)=>[{x:t.x+1,y:t.y},{x:t.x+2,y:t.y}]}',c);
c.boulderFrames=async(_session,_seconds,fn)=>{fn(0);fn(1);return true;};
let framed=[],missFocused=[],missSounds=0,impactSounds=0,contexts=0,missFlashes=0;
c.focusRangedAttacker=async(a,_ms,t)=>framed.push({...t});c.focusRangedMissTarget=async t=>missFocused.push({...t});c.playMissSound=()=>missSounds++;c.playRockImpactSound=()=>impactSounds++;c.flashAttack=(_a,_t,hit)=>{if(!hit)missFlashes++;};
c.window.AdventurePartyCombatResults={physical:async(fn,...args)=>{contexts++;return fn(...args);}};
let dice=20;c.d=n=>n===20?dice:4;
const makeRock=()=>({id:'r',state:'held',x:0,y:0,spin:0});
let r=makeRock();unit.carriedBoulder=r;await c.throwCombatBoulder(unit,target,r,c.game);assert.equal(target.hp,92);assert.equal(r.x,3,'Direct unit hit stops at impact');assert.equal(r.state,'ground');
dice=1;r=makeRock();unit.carriedBoulder=r;await c.throwCombatBoulder(unit,target,r,c.game);assert.equal(r.x,5);assert.equal(r.y,1,'Miss lands adjacent, then rolls two cells');assert.equal(contexts,2);assert.equal(missSounds,1);assert.equal(missFlashes,1);assert.equal(impactSounds,1);assert.equal(framed.at(-1).x,5);assert.equal(framed.at(-1).y,1);assert.equal(missFocused.at(-1).x,3);assert.equal(missFocused.at(-1).y,1);
const blocker={id:'blocker',name:'Blocker',x:4,y:1,hp:100,alive:true};c.allUnits=()=>[unit,target,blocker];r=makeRock();unit.carriedBoulder=r;await c.throwCombatBoulder(unit,target,r,c.game);assert.equal(blocker.hp,96);assert.equal(r.x,4,'Rolling contact stops at first unit');
c.allUnits=()=>[unit,target];c.architecturalWallBlocksWorldLine=(_a,b)=>b.x===4;r=makeRock();unit.carriedBoulder=r;await c.throwCombatBoulder(unit,target,r,c.game);assert.equal(r.x,3,'Wall stops rolling before crossing');
c.architecturalWallBlocksWorldLine=()=>false;c.isFirBlockedHex=(x,y)=>x===4&&y===1;r=makeRock();unit.carriedBoulder=r;await c.throwCombatBoulder(unit,target,r,c.game);assert.equal(r.x,3,'Tree stops rolling before entry');
console.log('PASS production throw: direct hit, adjacent miss, two-cell roll, half-damage unit contact, wall/tree stops');


// Invert the visible held-rock projection at every battlefield heading.
c.HEX_ROW=48;c.worldPointForHex=(x,y)=>({x:x*64+y*32,y:y*48});
for(let heading=0;heading<6;heading++){
 const angle=heading*Math.PI/3,cos=Math.cos(angle),sin=Math.sin(angle),squash=48/(64*Math.sqrt(3)/2),origin=c.worldPointForHex(unit.x,unit.y);
 c.battlefieldWorldAtScreen=screen=>({x:(screen.x-350)*cos+(screen.y-280)/squash*sin,y:-(screen.x-350)*sin*squash+(screen.y-280)*cos});
 const expected={x:1.3,y:4.1,z:-.8},wx=origin.x+expected.x*64/3.048,wy=origin.y+expected.z*48/(Math.sqrt(3)/2*3.048);
 const screen={x:350+wx*cos-wy/squash*sin,y:280+wx*sin*squash+wy*cos-expected.y*(64/3.048)*.823};
 const actual=c.adventurePartyBoulderReleasePosition(unit,screen,expected.y);
 for(const key of ['x','y','z'])assert.ok(Math.abs(actual[key]-expected[key])<1e-9,heading+': '+key);
}
let releaseObserved=false;r=makeRock();r.releasePose={p:[1.3,4.1,-.8],q:[0,0,0,1]};unit.carriedBoulder=r;
c.boulderFrames=async(_s,_t,fn)=>{fn(0);if(r.state==='flight'){releaseObserved=true;assert.ok(Math.abs(r.from.x-(1.3/3.048+.8/(Math.sqrt(3)*3.048)))<1e-9);assert.equal(r.flightStartHeight,4.1);assert.deepEqual(r.flightStartRotation,[0,0,0,1]);}fn(1);return true;};
await c.throwCombatBoulder(unit,target,r,c.game);assert.ok(releaseObserved);
console.log('PASS six-heading screen/hand release continuity and production flight origin');

