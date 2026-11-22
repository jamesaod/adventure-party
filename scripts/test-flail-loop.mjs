import assert from 'node:assert/strict';
import {bakeFlailLoop} from '../js/flail-loop.mjs';
const offset=f=>f.ball.map((v,k)=>v-f.tip[k]);
for(const seconds of [.12,1,1.137]){
 const settings={seconds,loop:true,length:.5,mass:1.5,fps:60,groundY:0,ballRadius:.15,poseAt:t=>({hand:[0,1,0],tip:[.12*Math.sin(t/seconds*Math.PI*2),1,.08*Math.cos(t/seconds*Math.PI*2)]})};
 const a=bakeFlailLoop(settings),b=bakeFlailLoop(settings),f=a.frames;
 assert.deepEqual(a,b);assert.equal(f[0].t,0);assert.equal(f.at(-1).t,seconds);
 const first=offset(f[0]),last=offset(f.at(-1));first.forEach((v,k)=>assert(Math.abs(v-last[k])<1e-10));
 for(const p of f){assert(p.ball.every(Number.isFinite));assert(p.ball[1]>=.15-1e-7);assert(Math.hypot(...offset(p))<=.500001);}
 if(seconds>=1){const dt=f[1].t,v0=offset(f[1]).map((v,k)=>(-3*first[k]+4*v-offset(f[2])[k])/(2*dt)),v1=offset(f.at(-2)).map((v,k)=>(3*last[k]-4*v+offset(f.at(-3))[k])/(2*dt));assert(Math.hypot(...v0.map((v,k)=>v-v1[k]))<.3,'Loop velocity must not jerk at wrap');}
}
const body={a:[0,.2,0],b:[0,1.4,0],radius:.2};
const f=bakeFlailLoop({seconds:1.137,loop:true,length:.6,mass:1.5,fps:60,groundY:0,ballRadius:.15,collidersAt:()=>[body],poseAt:t=>({hand:[.5,.6,0],tip:[.5,.6,.05*Math.sin(t*2*Math.PI/1.137)]})}).frames;
for(const p of f){assert(p.ball[1]>=.15-1e-7);const y=Math.max(.2,Math.min(1.4,p.ball[1]));assert(Math.hypot(p.ball[0],p.ball[1]-y,p.ball[2])>=.35-1e-6);assert(Math.hypot(...offset(p))<=.600001);}
console.log('PASS shared flail loops: exact duration/endpoints, smooth seam velocity, deterministic settling, short/fractional cycles, ground/body and chain constraints');
const recovered=bakeFlailLoop({seconds:1.137,loop:false,recover:true,length:.5,mass:1.5,fps:60,groundY:0,ballRadius:.15,poseAt:t=>({hand:[0,1,0],tip:[.2*Math.sin(t*4),1,0]})}).frames;
offset(recovered.at(-1)).forEach((v,k)=>assert(Math.abs(v-(k===1?-.5:0))<1e-8));
console.log('PASS non-looping recovery finishes at a constrained hanging offset');
