import assert from 'node:assert/strict';
import {createGpuPerformance} from '../js/combat-gpu-performance.mjs';
import {createPuddleParticles} from '../js/combat-puddle-particles.mjs';
let polls=0,available=false,disjoint=false,resultReads=0,deleted=0,created=0,work=0;
const gl={QUERY_RESULT_AVAILABLE:1,QUERY_RESULT:2,getExtension:()=>({GPU_DISJOINT_EXT:3,TIME_ELAPSED_EXT:4}),isContextLost:()=>false,
 getParameter(){polls++;return disjoint;},getQueryParameter(q,key){if(key===1)return available;resultReads++;return 2000000;},
 createQuery:()=>({id:++created}),deleteQuery(){deleted++;},beginQuery(){},endQuery(){}};
const perf=createGpuPerformance(gl),frame=()=>{perf.begin();perf.measure('models',()=>work++);perf.end();};
for(let i=0;i<14;i++)frame();assert.equal(polls,0);assert.equal(created,0);
frame();assert.equal(created,1);assert.equal(polls,1);
for(let i=0;i<15;i++)frame();assert.equal(created,2);assert.equal(resultReads,0,'Never read an unavailable result');
for(let i=0;i<15;i++)frame();assert.equal(created,2,'Pending query budget stays bounded');
available=true;for(let i=0;i<15;i++)frame();assert.equal(resultReads,2);assert.equal(perf.snapshot().times.models,2);assert.equal(work,60);
disjoint=true;for(let i=0;i<15;i++)frame();assert.equal(perf.snapshot().samples,0);assert.equal(deleted,3);
assert.equal(polls,5,'75 frames require 5 disjoint polls instead of 75');perf.dispose();
const particles=createPuddleParticles(),attrs=particles.mesh.geometry.attributes;
const view={matrix:[1,0,0,1,0,0],anchor:{x:0,y:0},zoom:1};
const particle={face:{},x:2,y:3,age:.1,vz:1,vx:2,vy:3,unit:4,squash:.5,height:.2,life:1,visibility:1};
const effects={particles:[],sampleFace:()=>true};
assert.equal(particles.update(effects,view),0);for(const a of Object.values(attrs))assert.equal(a.version,0);
effects.particles=Array.from({length:12},()=>({...particle}));assert.equal(particles.update(effects,view),12);
let bytes=0;for(const a of Object.values(attrs)){assert.deepEqual(a.updateRanges,[{start:0,count:12*a.itemSize}]);bytes+=a.updateRanges[0].count*4;}
assert.equal(bytes,288);assert(Math.abs(attrs.position.array[0]-2.8)<1e-6);assert(Math.abs(attrs.position.array[1]-3.6)<1e-6);
const versions=Object.values(attrs).map(a=>a.version);effects.particles=[];particles.update(effects,view);
assert.equal(particles.mesh.geometry.drawRange.count,0);assert.deepEqual(Object.values(attrs).map(a=>a.version),versions);
effects.particles=Array.from({length:384},()=>({...particle}));assert.equal(particles.update(effects,view),384);assert.equal(attrs.position.updateRanges[0].count,1152);
particles.dispose();console.log('PASS bounded asynchronous GPU polling (75 -> 5), disjoint cleanup, unchanged callback execution, particle uploads (9216 -> 288 bytes at 12 particles), empty/full buffers');
