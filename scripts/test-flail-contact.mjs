import assert from 'node:assert/strict';
import {bakeFlail} from '../js/flail-bake.mjs';
import {resolveFlailContacts} from '../js/flail-contact.mjs';
const capsule={a:[0,.3,0],b:[0,1.5,0],radius:.2};
const pushed=resolveFlailContacts([.05,1,0],[.8,1.4,0],1,{groundY:0,ballRadius:.15,capsules:[capsule]});assert(pushed.ball[0]>=.35-1e-8);
const floor=resolveFlailContacts([0,-1,0],[0,.4,0],1,{groundY:0,ballRadius:.15});assert.equal(floor.ball[1],.15);
const settings={length:.8,mass:1.5,totalSeconds:2,groundY:0,ballRadius:.15,recoveryStart:1,recoveryDuration:.5,poseAt:t=>({hand:[.5,.7,0],tip:[.5+.15*Math.sin(t*6),.6,0]}),collidersAt:()=>[capsule]};
const bake=bakeFlail(settings);assert.deepEqual(bake,bakeFlail(settings));
for(const f of bake.frames){assert(f.ball.every(Number.isFinite));assert(f.ball[1]>=.15-1e-8);const y=Math.max(.3,Math.min(1.5,f.ball[1]));assert(Math.hypot(f.ball[0],f.ball[1]-y,f.ball[2])>=.35-1e-6);assert(Math.hypot(...f.ball.map((v,i)=>v-f.tip[i]))<=.8+1e-5);}
console.log('PASS flail head contact: radius clearance, body separation, chain constraint, deterministic bake and collision-safe recovery.');

import * as T from '../assets/vendor/three/three.module.min.js';
import {createFlailBodyContacts} from '../js/flail-contact.mjs';
// A wide modeled torso must override the generic height-based capsule radius.
const body=new T.Group(),hips=new T.Bone(),chest=new T.Bone();
hips.name='hips';chest.name='chest';hips.position.y=.5;chest.position.y=1;hips.add(chest);body.add(hips);
const geometry=new T.BufferGeometry();
geometry.setAttribute('position',new T.Float32BufferAttribute([.42,1,0,-.42,1,0,0,1,.42],3));
geometry.setAttribute('skinIndex',new T.Uint16BufferAttribute(Array(3).fill([0,0,0,0]).flat(),4));
geometry.setAttribute('skinWeight',new T.Float32BufferAttribute(Array(3).fill([1,0,0,0]).flat(),4));
const mesh=new T.SkinnedMesh(geometry,new T.MeshBasicMaterial());body.add(mesh);body.updateMatrixWorld(true);mesh.bind(new T.Skeleton([hips,chest]));
const contacts=createFlailBodyContacts(T,body,{height:1.8}),initial=contacts();
assert(initial[0].radius>.42,'Body mesh should enlarge the torso collider');
const corrected=resolveFlailContacts([.35,1,0],[.9,1,0],.6,{ballRadius:.15,capsules:initial});
assert(corrected.ball[0]>.57,'Head must clear the actual wide torso');
hips.position.x=.3;body.updateMatrixWorld(true);
assert.equal(contacts()[0].a[0],.3,'Fitted bounds must follow animation');
const metreContacts=createFlailBodyContacts(T,body,{height:.9,toPoint:p=>p.multiplyScalar(.5)})();
assert(Math.abs(metreContacts[0].radius-initial[0].radius*.5)<1e-6,'Mesh fitting must use the caller collision space');
console.log('PASS mesh-fitted flail bounds: wide torso clearance, animated bones and coordinate conversion.');
// Reparented/cloned skins retain an old bindMatrixInverse until updateMatrixWorld.
// Merely refreshing matrixWorld leaves fitted bounds much larger than the mesh.
const beforeReparent=createFlailBodyContacts(T,body,{height:1.8})()[0].radius;
const holder=new T.Group();holder.position.set(3,4,-2);holder.add(body);holder.updateWorldMatrix(true,true);
const afterReparent=createFlailBodyContacts(T,body,{height:1.8})()[0].radius;
assert(Math.abs(afterReparent-beforeReparent)<1e-6,'Reparenting must not inflate skinned collision bounds');
console.log('PASS reparented skin bounds retain physical size.');

import {normalizeFlailTuning,validateFlailPhysics} from '../js/flail-tuning.mjs';
assert.equal(normalizeFlailTuning({length:.5,mass:1.5}).radius,.15);
assert.equal(normalizeFlailTuning({radius:2}).radius,.5);
assert.equal(normalizeFlailTuning({radius:.001}).radius,.01);
validateFlailPhysics({version:1,tuning:{length:.5,mass:1.5},bakes:{}});
assert.throws(()=>validateFlailPhysics({version:1,tuning:{length:.5,mass:1.5,radius:9},bakes:{}}));
assert.equal(resolveFlailContacts([0,-1,0],[0,.6,0],1,{groundY:0,ballRadius:.3}).ball[1],.3);

const scaledContacts=createFlailBodyContacts(T,body,{height:1.8,radiusScales:{'hips:chest':.5}})();
assert.equal(scaledContacts[0].id,'hips:chest');
assert(Math.abs(scaledContacts[0].radius-afterReparent*.5)<1e-6);
assert.equal(normalizeFlailTuning({}).damping,1);
validateFlailPhysics({version:1,tuning:{length:.5,mass:1.5,damping:0,bodyScales:{'hips:chest':.5}},bakes:{}});
assert.throws(()=>validateFlailPhysics({version:1,tuning:{length:.5,mass:1.5,damping:-1},bakes:{}}));
assert.throws(()=>validateFlailPhysics({version:1,tuning:{length:.5,mass:1.5,bodyScales:{'hips:chest':0}},bakes:{}}));
const swing={length:.8,mass:1.5,totalSeconds:5,poseAt:t=>({hand:[0,2,0],tip:[Math.min(t,.2)*4,2,0]}),fps:60};
const undamped=bakeFlail({...swing,damping:0}),damped=bakeFlail({...swing,damping:5});
const lateMotion=b=>b.frames.filter(f=>f.t>4).reduce((sum,f)=>sum+(f.ball[0]-f.tip[0])**2+f.ball[2]**2,0);
assert(lateMotion(damped)<lateMotion(undamped)*.5,'Damping reduces late pendulum motion without changing mass or length');
assert.deepEqual(bakeFlail(swing).frames,bakeFlail({...swing,damping:1}).frames);
console.log('PASS adjustable body radii and independent motion damping');
