import assert from 'node:assert/strict';
import {prepareBoulderPhysics,simulateBoulder,sampleBoulder,boulderLaunch,boulderLoft} from '../js/boulder-physics.mjs';
await prepareBoulderPhysics();
const points=[];for(const x of [-.6,.6])for(const y of [-.4,.4])for(const z of [-.5,.5])points.push(x,y,z);
for(const direction of [[1,0],[0,1],[-1,0],[0,-1]]){
 const input={points,start:{x:0,y:3,z:0},rotation:{x:0,y:0,z:0,w:1},target:{x:direction[0]*12,z:direction[1]*12},seconds:2};
 const sim=simulateBoulder(input),repeat=simulateBoulder(input);
 assert.deepEqual(sim.frames,repeat.frames);assert.ok(sim.contactAt>0);assert.ok(sim.frames.length<1800,'rock must settle');
 for(const f of sim.frames){assert.ok(Object.values(f.p).every(Number.isFinite));assert.ok(Math.abs(Math.hypot(...Object.values(f.q))-1)<.001);}
 const last=sim.frames.at(-1);assert.ok(last.p.y>0);assert.ok(Math.hypot(last.p.x-input.target.x,last.p.z-input.target.z)<6.5);assert.equal(sampleBoulder(sim,999).p.y,last.p.y);
 const blocked=simulateBoulder({...input,obstacles:[{x:direction[0]*11,z:direction[1]*11,half:{x:2,y:4,z:2}}]});assert.ok(blocked.blocked,'obstacle contact');
}
console.log('PASS fixed-step repeatability, four headings, normalized rotations, stable settling, roll budget and obstacle collision');

let previous=-1;
for(let d=0;d<=10;d+=.1){const h=boulderLoft(d);assert.ok(h>=previous-1e-10);previous=h;}
for(const d of [1,2,4,7,10])for(const y of [1,4,6]){
 const start={x:0,y,z:0},target={x:d*3.048,z:0},a=boulderLaunch(start,target),v=a.velocity,t=a.seconds;
 assert.ok(Math.abs(v.x*t-target.x)<1e-9);assert.ok(Math.abs(y+v.y*t-4.905*t*t-.45)<1e-8);
 assert.ok(Math.abs(a.apex-y-boulderLoft(d))<1e-8);
}
assert.ok(boulderLaunch({x:0,y:4,z:0},{x:6.096,z:0}).seconds<1.2,'close throws must be direct');
assert.equal(boulderLaunch({x:0,y:4,z:0},{x:6,z:0},{arcMode:'manual',seconds:3}).seconds,3);
console.log('PASS automatic loft curve, ballistic endpoints, release heights, short flight and manual override');

const release={x:2,y:3.7,z:-4},orientation={x:0,y:Math.sin(.3),z:0,w:Math.cos(.3)};
const continuous=simulateBoulder({points,start:release,rotation:orientation,target:{x:14,z:2}});
assert.deepEqual(continuous.frames[0].p,release);
assert.deepEqual(continuous.frames[0].q,orientation);
assert.deepEqual(sampleBoulder(continuous,0).p.toArray(),Object.values(release));
console.log('PASS exact position and orientation at release, before first physics step');
