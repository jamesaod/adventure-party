import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createEmbeddedArrowSystem,findEmbeddedArrowHit,EMBEDDED_ARROW_LIMIT} from '../js/combat-embedded-arrows.mjs';
import {captureDirectUnit} from '../js/combat-direct-units.mjs?v=outline-reuse2';
const root=new T.Group(),bone=new T.Bone();bone.name='Chest';
const geo=new T.BoxGeometry(1,2,1),n=geo.attributes.position.count;
geo.setAttribute('skinIndex',new T.Uint16BufferAttribute(new Array(n*4).fill(0),4));
geo.setAttribute('skinWeight',new T.Float32BufferAttribute(Array.from({length:n*4},(_,i)=>i%4===0?1:0),4));
const body=new T.SkinnedMesh(geo,new T.MeshStandardMaterial());root.add(body);body.add(bone);body.bind(new T.Skeleton([bone]));
const camera=new T.OrthographicCamera(-3,3,3,-3,.1,100);camera.position.set(0,0,10);camera.lookAt(0,0,0);camera.updateMatrixWorld(true);
const direction=new T.Vector3(0,0,-1),system=createEmbeddedArrowSystem(()=>{const g=new T.Group();g.add(new T.Mesh(new T.BoxGeometry(.02,1,.02),new T.MeshStandardMaterial()));return g;}),a={alive:true},b={alive:true};
const hit=findEmbeddedArrowHit(root,camera,new T.Vector2(0,0),direction);assert(hit);assert.equal(hit.object,body);
assert(system.add(root,a,hit,direction,.8));system.sync(root,a);
const arrow=root.children.find(o=>o.userData.embeddedArrow);const before=arrow.getWorldPosition(new T.Vector3()),local=bone.matrixWorld.clone().invert().multiply(arrow.matrixWorld);
bone.position.x=2;system.sync(root,a);const after=arrow.getWorldPosition(new T.Vector3());assert(Math.abs(after.x-before.x-2)<1e-8,'Follows bone translation');
bone.rotation.z=Math.PI/2;system.sync(root,a);const expected=bone.matrixWorld.clone().multiply(local);
assert(arrow.matrixWorld.elements.every((v,i)=>Math.abs(v-expected.elements[i])<1e-8),'Follows the full bone transform');
system.sync(root,b);assert.equal(arrow.visible,false,'Identical clean unit must not inherit arrows');system.sync(root,a);assert(arrow.visible);
a.alive=false;system.sync(root,a);const baked=captureDirectUnit(root,camera,{shareTextures:true});assert.equal(baked.group.children.length,2,'Corpse snapshot includes embedded arrow geometry');
system.sync(root,b);assert.equal(baked.group.children.length,2,'Frozen corpse survives reuse of the live rig');
for(let i=0;i<20;i++)system.add(root,a,hit,direction,.8);system.sync(root,a);assert.equal(root.children.filter(o=>o.userData.embeddedArrow&&o.visible).length,EMBEDDED_ARROW_LIMIT);
system.clear(a);system.sync(root,a);assert(root.children.filter(o=>o.userData.embeddedArrow).every(o=>!o.visible));
// A rigid shield retains the point in shield-local coordinates.
const shieldRoot=new T.Group(),shield=new T.Mesh(new T.BoxGeometry(1,1,.1),new T.MeshStandardMaterial());shield.name='shield';shieldRoot.add(shield);shieldRoot.updateMatrixWorld(true);
assert(system.add(shieldRoot,b,{object:shield,point:new T.Vector3(0,0,.05)},direction,.8));system.sync(shieldRoot,b);const lodged=shieldRoot.children.find(o=>o.userData.embeddedArrow),p=lodged.getWorldPosition(new T.Vector3());shield.position.y=1;system.sync(shieldRoot,b);assert(Math.abs(lodged.getWorldPosition(new T.Vector3()).y-p.y-1)<1e-8);
console.log('PASS mesh contact, bone motion, shield attachment, shared-rig isolation, corpse capture, cap and reset');

// Prepared pose assets can have unnamed rigid meshes rather than bones.
const rigid=new T.Group(),surface=new T.Mesh(new T.BoxGeometry(1,1,1),new T.MeshStandardMaterial());rigid.add(surface);rigid.updateMatrixWorld(true);const legacy={};
system.add(rigid,legacy,{object:surface,point:new T.Vector3(0,0,.5)},direction,.8);
const alternate=new T.Group();alternate.add(new T.Mesh(surface.geometry,surface.material));system.sync(alternate,legacy);
assert(alternate.children.some(o=>o.userData.embeddedArrow&&o.visible),'Unnamed prepared meshes retain attachments across pose assets');
console.log('PASS prepared pose attachment fallback');

// Uniform silhouette sampling must vary hits while always entering from the shooter.
let seed=123;const random=()=>((seed=(1664525*seed+1013904223)>>>0)/4294967296);
const target=new T.Group(),box=new T.Mesh(new T.BoxGeometry(2,3,1),new T.MeshStandardMaterial());target.add(box);
const hits=[];for(let i=0;i<32;i++)hits.push(findEmbeddedArrowHit(target,camera,new T.Vector2(0,0),new T.Vector3(0,0,-1),random).point);
assert(hits.every(p=>Math.abs(p.z-.5)<1e-6),'All hits are on the surface facing the shooter');
assert(new Set(hits.map(p=>p.x.toFixed(3)+','+p.y.toFixed(3))).size>28,'Hit positions spread across the body');
assert(Math.max(...hits.map(p=>p.y))-Math.min(...hits.map(p=>p.y))>2,'Hits cover multiple body heights');
const rear=findEmbeddedArrowHit(target,camera,new T.Vector2(),new T.Vector3(0,0,1),random);assert(Math.abs(rear.point.z+.5)<1e-6,'Reversing the shooter changes the impact face');
console.log('PASS random facing-surface distribution and reverse-direction hits');
