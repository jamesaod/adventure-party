import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {isIdleSlot,isMoveSlot} from '../js/workshop-action-slots.mjs';
const source=fs.readFileSync('js/combat-workshop-unit.mjs','utf8');
const start=source.indexOf('workshopSample(entity,walkSeconds,now,arrowScale=1){');
const body=source.slice(start+'workshopSample'.length,source.indexOf('  }};',start));
let evaluations=0,mixerCalls=0,bowCalls=0,selected={slot:'unarmed-idle',key:'idle:clip:0',time:0,animating:false,assignment:{clipId:'clip'}};
const group=new THREE.Group(),bone=new THREE.Bone();group.add(bone);
const mixer=new THREE.AnimationMixer(group),action=mixer.clipAction(new THREE.AnimationClip('clip',1,[new THREE.NumberKeyframeTrack(bone.uuid+'.position[x]',[0,1],[2,5])]));
const original=mixer.setTime.bind(mixer);mixer.setTime=t=>{mixerCalls++;return original(t);};
const context=vm.createContext({THREE,isIdleSlot,isMoveSlot,group,mixer,actions:new Map([['clip',action]]),shared:{},asset:{},treeHauler:null,flail:null,
 select:()=>selected,slot:'idle',giantSettleProgress:()=>0,rangedAimWeight:()=>0,
 perf:{count:()=>evaluations++},rangedAim:{restore(){},apply(){}},hand:{restore(){},apply(){}},grounding:{reset(){},apply(){},applyCorpse(){}},
 draft:{equipment:{}},equipment:{attachment:{setBowState(){bowCalls++;}}},bowArrowStateAt:()=>null});
const sample=vm.runInContext('(function'+body+'})',context);
const units=Array.from({length:40},()=>({alive:true,missileAmmoQuantity:10}));
for(let pass=0;pass<3;pass++)for(const unit of units)sample(unit,undefined,100,1);
assert.equal(evaluations,1);assert.equal(mixerCalls,1);assert.equal(bowCalls,1);assert.equal(bone.position.x,2);
units[0].missileAmmoQuantity=9;sample(units[0],undefined,100,1);assert.equal(evaluations,2);
sample(units[0],undefined,100,2);assert.equal(evaluations,3);
selected={...selected,key:'idle:clip:.5',time:.5};sample(units[0],undefined,100,2);assert.equal(evaluations,4);assert.equal(bone.position.x,3.5);
selected={...selected,slot:'one-handed-swing-move',animating:true};
let previous=evaluations;for(const unit of units)sample(unit,.5,100,1);assert.equal(evaluations-previous,40,'Moving units remain entity-specific');
selected={...selected,slot:'death',animating:false};previous=evaluations;for(const unit of units)sample(unit,undefined,100,1);assert.equal(evaluations-previous,40,'Corpses remain entity-specific');
selected={...selected,slot:'unarmed-idle'};
context.flail={restore(){},sample(){}};previous=evaluations;for(const unit of units)sample(unit,undefined,100,1);assert.equal(evaluations-previous,40,'Flail contacts remain entity-specific');
context.flail=null;context.treeHauler={update(){},restore(){},constrain(){},select:()=>selected};previous=evaluations;for(const unit of units)sample(unit,undefined,100,1);assert.equal(evaluations-previous,40,'Tree controllers remain entity-specific');
console.log('PASS production shared-idle sampler: 120 -> 1 mixer evaluations; posed bone equality, ammo/scale/clip invalidation and movement/death/flail/tree isolation');
