import fs from 'node:fs';import vm from 'node:vm';import {extractCombatFunction} from './combat-test-source.mjs';
const text=fs.readFileSync('js/combat-movement.js','utf8');const ctx={Math,footprintOffsetsForFacing:()=>[{x:0,y:0}],unitFootprintDefinition:()=>({rotates:false}),facingDirectionIndex:()=>0,combatWaterStepCost:()=>1,inside:()=>true,isWall:()=>false,isFirBlockedHex:()=>false,occupiedByAnyUnit:()=>false,worldPointForHex:(x,y)=>({x,y}),architecturalWallBlocksWorldLine:()=>false};vm.createContext(ctx);
for(const n of ['roundedMovementHex','sampleCombatWalkCurve','combatWalkArc','combatWalkCurveClear','prepareCombatWalkPath'])vm.runInContext(extractCombatFunction(text,n),ctx);
const paths=[[[0,0],[1,0]],[[0,0],[1,0],[1,1],[2,1]],[[0,0],[0,1],[-1,2],[-2,2]],[[-2,0],[-1,0],[0,0],[1,0]]];
const cases=[];
for(const wet of [false,true])for(const path of paths){ctx.combatWaterStepCost=()=>wet?1.5:1;const route=ctx.prepareCombatWalkPath({},path.map(([x,y])=>({x,y})));cases.push({wet,path,curves:route.slice(1).map(s=>{const a=ctx.combatWalkArc(s.walkCurve);return {points:s.walkCurve.map(p=>[p.x,p.y]),length:a.length,parameters:[0,.2,.5,.9,1].map(t=>a.parameter(t))};})});}
fs.writeFileSync('native/godot/generated/walk-presentation-fixtures.json',JSON.stringify(cases,null,2)+'\n');console.log('WALK_FIXTURES_PASS',cases.length,'original curve/arc cases');

const rules=fs.readFileSync('js/combat-audio-rules.js','utf8');vm.runInContext(rules,ctx);
const surfaces=[];
for(const kind of ['grass','dirt','stone'])for(const wear of [0,.49,.5,1])for(const wetness of [0,.59,.6])for(const water of [0,.002,.003])for(const indoor of [false,true])for(const snow of [false,true]){const input={kind,wear,wetness,water,indoor,snow};surfaces.push({...input,expected:ctx.combatFootstepSurface(input)||''});}
fs.writeFileSync('native/godot/generated/footstep-fixtures.json',JSON.stringify(surfaces)+'\n');console.log('FOOTSTEP_FIXTURES_PASS',surfaces.length);
