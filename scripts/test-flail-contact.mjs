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
