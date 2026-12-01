import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createAnimationArrayPool} from '../js/combat-animation-arrays.mjs';
const pool=createAnimationArrayPool({hash:()=>0}); // Force collisions: equality must be exact.
const clip=(root,values=[0,10])=>new T.AnimationClip('move',1,[new T.NumberKeyframeTrack(root.uuid+'.position[x]',[0,1],values)]);
const a=new T.Object3D(),b=new T.Object3D(),ca=pool.share(clip(a)),cb=pool.share(clip(b));
assert.notEqual(ca,cb);assert.notEqual(ca.tracks[0],cb.tracks[0]);assert.notEqual(ca.tracks[0].name,cb.tracks[0].name);
assert.equal(ca.tracks[0].times,cb.tracks[0].times);assert.equal(ca.tracks[0].values,cb.tracks[0].values);
const changed=pool.share(clip(b,[0,11]));assert.notEqual(changed.tracks[0].values,ca.tracks[0].values);
const before=Array.from(ca.tracks[0].values),ma=new T.AnimationMixer(a),mb=new T.AnimationMixer(b),aa=ma.clipAction(ca),ab=mb.clipAction(cb);
aa.play();ab.play();ma.setTime(.2);mb.setTime(.7);assert.equal(a.position.x,2);assert.equal(b.position.x,7);
ab.paused=true;ma.update(.1);mb.update(.1);assert.ok(Math.abs(a.position.x-3)<1e-6);assert.equal(b.position.x,7);
aa.stop();assert.equal(b.position.x,7);ab.paused=false;ab.setLoop(T.LoopOnce,1);ab.clampWhenFinished=true;mb.update(1);assert.equal(b.position.x,10);
assert.deepEqual(Array.from(ca.tracks[0].values),before,'Sampling must not mutate shared values');
const limited=createAnimationArrayPool({maxEntries:1});const held=limited.share(clip(a));limited.share(clip(b,[0,33]));assert.deepEqual(Array.from(held.tracks[0].values),[0,10]);
console.log('PASS exact sharing, collision rejection, private bindings/actions/timing, pause/stop/end isolation and metadata eviction');
