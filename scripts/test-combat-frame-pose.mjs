import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createFramePoseCoordinator,framePoseInputKey} from '../js/combat-frame-pose.mjs';
const root=new T.Group(),bone=new T.Bone();root.add(bone);bone.morphTargetInfluences=[0];
const asset={group:root},frame={asset},a={alive:true,missileAmmoQuantity:4},b={alive:true,missileAmmoQuantity:1};let samples=0,clock=100;const counts={};
const coordinator=createFramePoseCoordinator({now:()=>clock,count:k=>counts[k]=(counts[k]||0)+1,sample:(f,e,seconds,now)=>{samples++;bone.position.x=seconds;bone.visible=e.missileAmmoQuantity>0;bone.morphTargetInfluences[0]=seconds;root.updateMatrixWorld(true);asset.workshopPoseKey=String(seconds);return {asset,now,animating:true};}});
const use=(e,seconds,epoch,consume,width=100,f=frame)=>coordinator.use(e,f,width,epoch,framePoseInputKey(e,seconds,0),seconds,consume);
for(const pass of ['body','shadow','outline']){use(a,.2,1,p=>{assert.equal(bone.position.x,.2);assert.equal(p.now,100);});clock++;}
assert.equal(samples,1,'Preparation is independent of pass order');
use(b,.8,1,()=>{});use(a,.2,1,()=>assert.equal(bone.position.x,.2));assert.equal(bone.position.x,.8,'Other actor restored');assert.equal(samples,2);
assert.throws(()=>use(a,.2,1,()=>{throw Error('draw failure');}));assert.equal(bone.position.x,.8);
use(a,.2,2,p=>assert.equal(p.now,103));assert.equal(samples,3,'New frame prepares again');
a.missileAmmoQuantity=0;use(a,.2,2,()=>assert.equal(bone.visible,false));assert.equal(samples,4);
a.rangedAim={angle:.1,started:0,releaseAt:10};use(a,.2,2,()=>{});a.rangedAim.angle=.5;use(a,.2,2,()=>{});assert.equal(samples,6,'In-place aim edits invalidate');
a.inventory=[{equipped:true,catalogItemId:'bow'}];use(a,.2,2,()=>{});a.inventory[0].equipped=false;use(a,.2,2,()=>{});assert.equal(samples,8,'In-place equipment edits invalidate');
use(a,.3,2,()=>{});use(a,.3,2,()=>{},120);use(a,.3,2,()=>{},120,{asset});assert.equal(samples,11,'Time, width and frame identity invalidate');
use(a,.3,2,()=>{},120);assert.equal(samples,12);root.add(new T.Object3D());use(a,.3,2,()=>{},120);assert.equal(samples,13,'Changed attachment hierarchy prepares again');
assert.notEqual(framePoseInputKey(a,.3,0),framePoseInputKey(a,.3,1));
console.log('PASS first-pass preparation, frame clock, interleaved actors, exception restoration and presentation invalidation');
