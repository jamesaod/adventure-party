import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGpuPerformance} from '../js/combat-gpu-performance.mjs';
let generation=0,lost=false,available=false,disjoint=false,supported=true,active=null,created=0,extensions=0;
const deleted=[];
const gl={QUERY_RESULT_AVAILABLE:1,QUERY_RESULT:2,
 getExtension(){extensions++;return supported?{GPU_DISJOINT_EXT:3,TIME_ELAPSED_EXT:10+generation}:null;},
 isContextLost:()=>lost,getParameter:()=>disjoint,
 createQuery:()=>({generation,id:++created}),
 beginQuery(target,q){assert.equal(target,10+generation);assert.equal(active,null);active=q;},
 endQuery(target){assert.equal(target,10+generation);assert.ok(active);active=null;},
 deleteQuery(q){assert.equal(q.generation,generation,'Do not delete invalid pre-loss handles');deleted.push(q);},
 getQueryParameter(q,p){assert.equal(q.generation,generation,'Do not poll invalid pre-loss handles');return p===1?available:2e6;}
};
const p=createGpuPerformance(gl);
let calls=0;
function frames(n){for(let i=0;i<n;i++){p.begin();assert.equal(p.measure('Models',()=>{calls++;return 7;}),7);p.end();}}
frames(30);assert.equal(created,2);frames(30);assert.equal(created,2,'Bound pending frames');assert.equal(calls,60);
lost=true;active=null;p.contextLost();assert.equal(p.snapshot().samples,0);
generation++;lost=false;p.contextRestored();assert.equal(extensions,2);
available=true;frames(30);assert.ok(created>2);assert.equal(p.snapshot().times.Models,2);assert.equal(p.snapshot().samples,1);
disjoint=true;frames(15);assert.equal(p.snapshot().samples,0);assert.equal(p.snapshot().times.Models,undefined);disjoint=false;
// Loss in a measured callback must not end or retain its invalid query.
for(let i=0;i<14;i++){p.begin();p.end();}p.begin();
p.measure('Loss',()=>{lost=true;active=null;p.contextLost();});p.end();
generation++;lost=false;supported=false;p.contextRestored();assert.equal(p.snapshot().supported,false);
const before=created;frames(30);assert.equal(created,before,'Unsupported timing still executes rendering');
supported=true;p.contextRestored();frames(30);assert.equal(p.snapshot().times.Models,2);
// Rendering errors must still close the query, allowing subsequent rendering.
for(let i=0;i<14;i++){p.begin();p.end();}p.begin();
assert.throws(()=>p.measure('Failure',()=>{throw Error('render failure');}),/render failure/);assert.equal(active,null);p.end();
p.dispose();assert.equal(p.snapshot().samples,0);assert.ok(deleted.length);
const owner=readFileSync(new URL('../js/combat-webgl.mjs',import.meta.url),'utf8');
assert.match(owner,/const lostListener=[^\n]*gpuPerf\.contextLost\(\)/);
assert.match(owner,/const restoredListener=[^\n]*gpuPerf\.contextRestored\(\)/);
console.log('PASS GPU timing backpressure, restoration, disjoint reset, extension reacquisition, unsupported fallback, callback failure and owner lifecycle');
