import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {snapshotGpuCaster} from '../js/combat-gpu-casters.mjs';
const group=new THREE.Group(),geometry=new THREE.BufferGeometry();
geometry.setAttribute('position',new THREE.Float32BufferAttribute([0,0,0,1,0,0,0,1,0],3));
geometry.setAttribute('skinIndex',new THREE.Uint16BufferAttribute(Array(12).fill(0),4));
geometry.setAttribute('skinWeight',new THREE.Float32BufferAttribute([1,0,0,0,1,0,0,0,1,0,0,0],4));
const mesh=new THREE.SkinnedMesh(geometry,new THREE.MeshBasicMaterial()),bone=new THREE.Bone();mesh.add(bone);mesh.bind(new THREE.Skeleton([bone]));group.add(mesh);
const camera=new THREE.OrthographicCamera(-2,2,2,-2,.1,100);camera.position.set(2,3,5);camera.lookAt(0,0,0);
let updates=0;const update=group.updateMatrixWorld;group.updateMatrixWorld=function(...args){updates++;return update.apply(this,args);};
for(const angle of [0,.5,1.3]){
 group.rotation.y=angle;bone.position.x=angle;group.updateMatrixWorld(true);const baseline=snapshotGpuCaster(group,camera),before=updates,reused=snapshotGpuCaster(group,camera,{transformsReady:true});
 assert.equal(updates,before);assert.deepEqual(reused,baseline,'Prepared snapshots exactly match full updates');
 const held=reused.parts[0].bones.slice();bone.position.x+=1;group.updateMatrixWorld(true);snapshotGpuCaster(group,camera,{transformsReady:true});assert.deepEqual(reused.parts[0].bones,held,'Later shared rig poses cannot mutate queued palettes');
}
const before=updates;group.position.x=5;snapshotGpuCaster(group,camera);assert.equal(updates,before+1,'Default callers still refresh transforms');
console.log('PASS shadow transform reuse matches matrices/bones/camera, preserves queued snapshots and refreshes unprepared callers');
