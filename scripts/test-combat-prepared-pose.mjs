import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createPreparedPoseCache} from '../js/combat-prepared-pose.mjs';
const cache=createPreparedPoseCache(),root=new THREE.Group(),bone=new THREE.Bone(),weapon=new THREE.Object3D();root.add(bone);bone.add(weapon);
weapon.morphTargetInfluences=[0,.5];
const asset={group:root,workshopPoseKey:'idle'},frame={asset},a={alive:true},b={alive:true};
const mixer=new THREE.AnimationMixer(root),clip=new THREE.AnimationClip('walk',1,[new THREE.NumberKeyframeTrack(bone.uuid+'.position[y]',[0,1],[0,10])]);
mixer.clipAction(clip).play();
function sample(unit,time,epoch){mixer.setTime(time);weapon.visible=unit===a;weapon.morphTargetInfluences[0]=time;root.rotation.y=time;root.updateMatrixWorld(true);asset.workshopPoseKey=String(time);cache.save(unit,frame,100,epoch,{asset,yaw:time,animating:true});return bone.matrixWorld.toArray();}
const aa=sample(a,.2,1),bb=sample(b,.7,1);
assert.equal(cache.has(a,frame,100,1),true);
assert.equal(cache.has(a,frame,100,2),false);
assert.deepEqual(bone.matrixWorld.toArray(),bb,'Availability probe does not touch shared transforms');
cache.use(a,frame,100,1,pose=>{assert(pose);assert.deepEqual(bone.matrixWorld.toArray(),aa);assert.equal(weapon.visible,true);assert.equal(weapon.morphTargetInfluences[0],.2);assert.equal(asset.workshopPoseKey,'0.2');});
assert.deepEqual(bone.matrixWorld.toArray(),bb);assert.equal(weapon.visible,false);assert.equal(asset.workshopPoseKey,'0.7');
assert.throws(()=>cache.use(a,frame,100,1,()=>{throw Error('draw failed');}),/draw failed/);
assert.deepEqual(bone.matrixWorld.toArray(),bb,'Throw restores previous shared rig');
cache.use(b,frame,100,1,p=>assert(p));
// Body and outline passes borrow the same actor without contaminating another rig.
for(let pass=0;pass<3;pass++){
 cache.use(a,frame,100,1,p=>{assert(p);assert.deepEqual(bone.matrixWorld.toArray(),aa);});
 assert.deepEqual(bone.matrixWorld.toArray(),bb,'Repeated passes restore the other actor');
}
for(const args of [[a,frame,100,2],[a,frame,90,1],[a,{asset},100,1]])cache.use(...args,p=>assert.equal(p,null));
a.alive=false;cache.use(a,frame,100,1,p=>assert.equal(p,null));a.alive=true;
const newer=sample(a,.4,2);cache.use(a,frame,100,2,p=>{assert(p);assert.deepEqual(bone.matrixWorld.toArray(),newer);assert.notDeepEqual(newer,aa);});
root.add(new THREE.Object3D());cache.use(a,frame,100,2,p=>assert.equal(p,null));
console.log('PASS per-unit animation poses, morphs, visibility, exception restoration, frame/identity/death/topology invalidation');
