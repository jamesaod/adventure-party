import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {removeWorkshopRootTravel,createWorkshopGrounding} from '../js/workshop-grounding.mjs';

const group=new THREE.Group(),model=new THREE.Group(),hips=new THREE.Bone();
group.add(model);model.add(hips);hips.name='mixamorigHips';
const feet=['mixamorigLeftFoot','mixamorigRightFoot'].map(name=>{const b=new THREE.Bone();b.name=name;hips.add(b);return b;});
feet[0].position.set(-.2,0,0);feet[1].position.set(.2,0,0);
group.scale.setScalar(2);group.rotation.y=.7;group.position.set(3,4,5);
const clip=new THREE.AnimationClip('travel',1,[
 new THREE.VectorKeyframeTrack(hips.uuid+'.position',[0,1],[1,2,3,4,5,6]),
 new THREE.VectorKeyframeTrack(feet[0].uuid+'.position',[0,1],[0,0,0,1,2,3])
]);
removeWorkshopRootTravel(clip,model);
assert.deepEqual([...clip.tracks[0].values],[1,2,3,1,5,3]);
assert.deepEqual([...clip.tracks[1].values],[0,0,0,1,2,3]);
const grounding=createWorkshopGrounding(THREE,model,group),point=new THREE.Vector3();
hips.position.y=3;grounding.apply();
assert(Math.abs(feet[0].getWorldPosition(point).y-4)<1e-6);
grounding.reset();assert.equal(model.position.y,0);
hips.position.y=1;grounding.apply();
assert(Math.abs(feet[1].getWorldPosition(point).y-4)<1e-6);
console.log('Workshop root travel and grounding preserve limb motion, world scale and reset without drift.');

// A corpse must follow the ground even after the battlefield group moves.
const corpseGroup=new THREE.Group(),corpseModel=new THREE.Group();corpseGroup.add(corpseModel);
const geom=new THREE.BoxGeometry(1,2,1);geom.translate(0,1,0);
const count=geom.attributes.position.count;
geom.setAttribute('skinIndex',new THREE.Uint16BufferAttribute(new Uint16Array(count*4),4));
const weights=new Float32Array(count*4);for(let i=0;i<count;i++)weights[i*4]=1;
geom.setAttribute('skinWeight',new THREE.Float32BufferAttribute(weights,4));
const skin=new THREE.SkinnedMesh(geom,new THREE.MeshBasicMaterial()),bone=new THREE.Bone();
skin.add(bone);skin.bind(new THREE.Skeleton([bone]));corpseModel.add(skin);
const cg=createWorkshopGrounding(THREE,corpseModel,corpseGroup);
corpseGroup.position.y=5;bone.position.y=2;cg.applyCorpse();skin.computeBoundingBox();
assert(Math.abs(skin.boundingBox.clone().applyMatrix4(skin.matrixWorld).min.y-5)<1e-6);
cg.reset();bone.position.y=3;cg.applyCorpse();skin.computeBoundingBox();
assert(Math.abs(skin.boundingBox.clone().applyMatrix4(skin.matrixWorld).min.y-5)<1e-6);
console.log('PASS corpse body grounding after animation, translation and repeated reset.');

const {isWorkshopLocomotionClip}=await import('../js/workshop-grounding.mjs');
assert(isWorkshopLocomotionClip({assignments:{}},{id:'walk',name:'Great Sword Walk'}));
assert(isWorkshopLocomotionClip({assignments:{'armed-move':[{clipId:'custom'}]}},{id:'custom',name:'Swagger'}));
assert(isWorkshopLocomotionClip({assignments:{}},{id:'custom',name:'Locomotion',actionProfiles:['move']}));
assert(!isWorkshopLocomotionClip({assignments:{}},{id:'attack',name:'Great Sword Attack'}));
for(let loop=0;loop<4;loop++)for(const y of [-3,-1,0,2,0]){grounding.reset();hips.position.y=y;grounding.apply();assert(Math.abs(feet[0].getWorldPosition(point).y-4)<1e-6);}
grounding.reset();assert.equal(model.position.y,0);
console.log('PASS saved Great Sword Walk identification, armed walk assignment, and repeated below-ground/root-loop correction without drift');

// Nested CC5 hips are Z-up in their parent's frame: preserve height and sway,
// remove only net horizontal cycle travel, and do not alter action clips.
const ccModel=new THREE.Group(),ccRoot=new THREE.Bone(),ccHip=new THREE.Bone();ccRoot.name='RL_BoneRoot';ccHip.name='CC_Base_Hip';ccModel.add(ccRoot);ccRoot.add(ccHip);ccRoot.rotation.x=-Math.PI/2;ccModel.updateMatrixWorld(true);
const ccClip=new THREE.AnimationClip('Great Sword Walk',1,[new THREE.VectorKeyframeTrack(ccHip.uuid+'.position',[0,.5,1],[0,0,40,20,-30,43,35,-72,40])]);
const untouched=ccClip.clone();removeWorkshopRootTravel(untouched,ccModel);assert.deepEqual([...untouched.tracks[0].values],[...ccClip.tracks[0].values],'Non-locomotion actions preserve hip translations');
removeWorkshopRootTravel(ccClip,ccModel,{locomotion:true});const values=ccClip.tracks[0].values;
for(const k of [0,1])assert(Math.abs(values[k]-values[6+k])<1e-5,'No horizontal jump at cycle reset');
assert(Math.abs(values[5]-43)<1e-5,'Vertical bob is preserved in parent-local Z');
assert(Math.abs(values[3]-2.5)<1e-5&&Math.abs(values[4]-6)<1e-5,'Cyclic sway is preserved');
console.log('PASS nested CC5 locomotion drift, Z-up vertical motion, sway and action isolation');

// A rotated local AABB can have a low corner not occupied by the body.
const exactGroup=new THREE.Group(),exactModel=new THREE.Group();exactGroup.add(exactModel);
const exactGeometry=new THREE.BufferGeometry();exactGeometry.setAttribute('position',new THREE.Float32BufferAttribute([-1,0,0,1,2,0,-1,0,1],3));exactGeometry.setAttribute('skinIndex',new THREE.Uint16BufferAttribute(new Uint16Array(12),4));exactGeometry.setAttribute('skinWeight',new THREE.Float32BufferAttribute([1,0,0,0,1,0,0,0,1,0,0,0],4));
const exactSkin=new THREE.SkinnedMesh(exactGeometry,new THREE.MeshBasicMaterial()),exactBone=new THREE.Bone();exactSkin.add(exactBone);exactSkin.bind(new THREE.Skeleton([exactBone]));exactModel.add(exactSkin);
const exactGrounding=createWorkshopGrounding(THREE,exactModel,exactGroup);
exactSkin.rotation.z=-Math.PI/4;exactGroup.updateMatrixWorld(true);
exactSkin.computeBoundingBox();const imaginaryFloor=exactSkin.boundingBox.clone().applyMatrix4(exactSkin.matrixWorld).min.y;
const actualFloor=()=>{exactGroup.updateMatrixWorld(true);let floor=Infinity;for(let i=0;i<3;i++)floor=Math.min(floor,exactSkin.getVertexPosition(i,new THREE.Vector3()).applyMatrix4(exactSkin.matrixWorld).y);return floor;};
assert(actualFloor()-imaginaryFloor>1,'Fixture reproduces empty bounding-box space beneath body');
exactGrounding.applyCorpse();assert(Math.abs(actualFloor())<1e-6,'Actual posed body touches the support plane');
exactGrounding.reset();exactGrounding.applyCorpse();assert(Math.abs(actualFloor())<1e-6,'Repeated corpse evaluation cannot drift upward');
console.log('PASS rotated corpse uses actual mesh floor, not an empty bounding-box corner');
