import assert from 'node:assert/strict';
import {createNavigationClient} from '../js/combat-navigation-client.mjs';
const workers=[];class Fake{constructor(){workers.push(this);}postMessage(job){this.job=job;}terminate(){this.stopped=true;}}
const client=createNavigationClient({WorkerClass:Fake}),snapshot=()=>({field:{data:new Float32Array(4)}}),a={},b={};
client.prepare([a],snapshot);assert.equal(client.depth({x:0,y:0},{x:1,y:0},[{x:0,y:0}]),null);const first=workers[0];first.onmessage({data:{ready:true}});client.prepare([a],snapshot);assert.equal(workers.length,1);
client.prepare([b],snapshot);assert.equal(first.stopped,true);first.onmessage({data:{epoch:first.job.epoch,grid:{}}});assert.equal(client.stats.discarded,1);
const w=workers[1];w.onmessage({data:{ready:true}});const grid={minX:0,maxX:0,minY:0,maxY:0,width:1,dirs:[{x:1,y:0}],depths:new Float64Array([.5])};w.onmessage({data:{epoch:w.job.epoch,grid,computeMs:1}});assert.equal(client.depth({x:0,y:0},{x:1,y:0},[{x:0,y:0}]),.5);
client.prepare([a],snapshot);assert.equal(client.depth({x:0,y:0},{x:1,y:0},[{x:0,y:0}]),null);workers[2].onerror({message:'failure'});assert.equal(client.stats.state,'fallback');client.dispose();assert.equal(workers[2].stopped,true);assert.equal(globalThis.adventurePartyWorkerPerformance.has(client.stats),false);
console.log('PASS navigation invalidation, same-snapshot reuse, stale reply rejection, failure fallback and disposal');
