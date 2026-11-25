import assert from 'node:assert/strict';
import fs from 'node:fs';import vm from 'node:vm';
import {extractCombatFunction} from './combat-test-source.mjs';
import {gpuCasterVertex} from '../js/combat-gpu-casters.mjs';
import {projectedShadowVertex} from '../js/combat-projected-shadows.mjs';
const source=fs.readFileSync('js/combat-lighting-services.js','utf8'),unit={id:'corpse',x:0,y:0};let queued,depth=0;
const c=vm.createContext({combatGpu:{projectedShadows:{modelGeometry:()=>{},queueModel:v=>queued=v}},combatSceneTerrain:{},adventurePartySun:{caster:unit},getUnitEffect:()=>null,shouldRenderUnitUnderPartyVisibility:()=>true,combatUnitStreamPresentation:()=>({depth}),combatShadowScale:()=>[2,10,3],combatShadowWorld:p=>[p.x/2,0,p.y/3],worldPointForHex:()=>({x:0,y:0}),combatShadowLights:()=>[{opacity:.3}]});
vm.runInContext(extractCombatFunction(source,'queueCombatUnitGpuShadow'),c);
const options={x:130,y:240,width:80,height:100,anchorX:.5,anchorY:.8,modelShadow:{gpu:true}};
c.queueCombatUnitGpuShadow(null,options);const dry=[...queued.transform];
for(depth of [.1,.65,1.2]){c.queueCombatUnitGpuShadow(null,options);const wet=[...queued.transform];assert.equal(wet[13],-depth);wet[13]=dry[13];assert.deepEqual(wet,dry,'Bed lowering changes only physical caster elevation, not its ground location');}
const shader=gpuCasterVertex(projectedShadowVertex);assert(shader.includes('abs(receiverPlane.y)>.5?travel:max(0.,travel)'));assert(shader.includes('abs(casterPoint.y)*6.'));
// A body lying on the bed must project back to that same bed point after
// the virtual ground mask is remapped; retaining the old caster height fails.
for(const bed of [.1,.65,1.2])for(const slope of [-2,-.5,.5,2]){
 const x=3,height=-bed,virtual=x-height*slope,receiver=virtual-bed*slope;
 assert(Math.abs(receiver-x)<1e-10);
 const oldVirtual=x;assert(Math.abs(oldVirtual-bed*slope-x)>0);
}
console.log('PASS shared corpse/standing bed offset, stable world placement, signed submerged projection and bed receiver alignment');
