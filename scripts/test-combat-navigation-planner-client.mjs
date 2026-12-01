import assert from 'node:assert/strict';
import {Worker} from 'node:worker_threads';
import {createNavigationPlanner} from '../js/combat-navigation-planner-client.mjs';
class NodeWorker{
 constructor(){this.worker=new Worker(`const {parentPort}=require('node:worker_threads');globalThis.onmessage=null;globalThis.postMessage=data=>parentPort.postMessage(data);parentPort.on('message',data=>globalThis.onmessage?.({data}));import(${JSON.stringify(new URL('../js/combat-navigation-worker.mjs',import.meta.url).href)});`,{eval:true});this.worker.on('message',data=>this.onmessage?.({data}));this.worker.on('error',error=>this.onerror?.({message:error.message}));}
 postMessage(message){this.worker.postMessage(message);}terminate(){void this.worker.terminate();}
}
const spec={single:true,positionOnly:true,mode:'pose',start:{x:0,y:0,facingHex:0},maxSteps:6,candidates:[{index:0,rank:[]}]};
const evaluate=({node})=>node.x===4?{goal:true,edges:[]}:{goal:false,edges:[{node:{x:node.x+1,y:0,facingHex:0},steps:1}]};
const client=createNavigationPlanner({WorkerClass:NodeWorker});
const result=await client.run(spec,evaluate);assert.equal(result.found.path.length,5);assert.ok(client.stats.queries<5,'nearby queries should batch');
let valid=true;const cancelled=await client.run({...spec,positionOnly:false},q=>{valid=false;return evaluate(q);},()=>valid);assert.equal(cancelled,null);assert.equal(client.stats.cancelled,1);
const pending=client.run(spec,evaluate);client.dispose();assert.equal(await pending,null);assert.equal(globalThis.adventurePartyWorkerPerformance.has(client.stats),false);
for(const WorkerClass of [null,class{constructor(){throw Error('blocked worker');}},class extends NodeWorker{postMessage(){queueMicrotask(()=>this.onerror({message:'worker crash'}));}}]){
 const fallback=createNavigationPlanner({WorkerClass});const actual=await fallback.run(spec,evaluate);assert.deepEqual(actual,result);assert.equal(fallback.stats.fallbacks,1);fallback.dispose();
}
console.log('PASS real worker batching, cancellation, disposal, unavailable/startup/crash fallback and identical fallback routes');
