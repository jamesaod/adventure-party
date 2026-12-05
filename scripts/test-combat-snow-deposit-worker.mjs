import assert from 'node:assert/strict';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs?v=natural-ac1';
import {createSnowDepositExecutor} from '../js/combat-snow-deposit-worker.mjs';
import {createHexSnow} from '../js/combat-snow-state.mjs?v=water1';
import {createSnowDepositClient} from '../js/combat-snow-deposit-client.mjs';
const hex=createHexSnow();hex.update([{snowEligible:1,snowHex:'0,0',points:[{x:0,y:0},{x:32,y:0},{x:32,y:32},{x:0,y:32}]}]);
const main=createSnowCoatCoverage(),reference=createSnowCoatCoverage();for(const c of [main,reference])c.configure([0,0,32,32],32,32,hex.hexes);
const rng=()=>{let n=12345;return ()=>((n=Math.imul(n,1664525)+1013904223>>>0)/4294967296);};
const work=createSnowDepositExecutor();const run=rng(),ref=rng();
for(let batch=0;batch<5;batch++){
 const result=work({...(batch===0?{state:structuredClone(main.exportDepositState()),cells:[...hex.hexes.values()]}:{}),wanted:100,landed:[],hot:[]},run);
 for(let i=0;i<100;i++)reference.deposit(hex.spawn(ref),ref);
 main.applyDepositPatch(result.patch);assert.deepEqual(main.coverage,reference.coverage);assert.equal(main.progress,reference.progress);
 for(let y=0;y<32;y++)for(let x=0;x<32;x++)assert.deepEqual(main.sample(x,y),reference.sample(x,y));
}
// Local edits after worker results rebuild the indexes; never use stale holes.
main.melt(['0,0'],.5);reference.melt(['0,0'],.5);assert.deepEqual(main.coverage,reference.coverage);
const a=rng(),b=rng();for(let i=0;i<100;i++){main.deposit(hex.spawn(a),a);reference.deposit(hex.spawn(b),b);}assert.deepEqual(main.coverage,reference.coverage);
class FakeWorker{static instance;constructor(){FakeWorker.instance=this;}postMessage(job){this.job=job;}terminate(){this.terminated=true;}}
let clock=0;const client=createSnowDepositClient({WorkerClass:FakeWorker,now:()=>clock});
assert.ok(client.submit(main,hex.hexes,1,[],[],0));assert.equal(client.submit(main,hex.hexes,1,[],[],0),false);
main.clear();FakeWorker.instance.onmessage({data:{computeMs:1}});assert.equal(client.take(main,0).valid,false);
client.submit(main,hex.hexes,1,[],[],1);clock=10001;assert.ok(client.take(main,1).result.error);assert.equal(client.available,false);client.dispose();
assert.equal(globalThis.adventurePartyWorkerPerformance.size,0);
console.log('PASS worker deposition matches original grains, local edits rebuild indexes, stale results rejected, timeout falls back, cleanup');

// Melting includes the fourth deep-snow channel and can run without snowfall.
main.adjustDepth(5);reference.adjustDepth(5);
const meltWork=createSnowDepositExecutor();
const meltJob={state:structuredClone(main.exportDepositState()),cells:[...hex.hexes.values()],wanted:0,landed:[],hot:[],melts:[{keys:['0,0'],amount:.25},{keys:['0,0'],amount:.5}]};
const melted=meltWork(meltJob);for(const op of meltJob.melts)reference.melt(op.keys,op.amount);main.applyDepositPatch(melted.patch);
for(let y=0;y<32;y++)for(let x=0;x<32;x++)assert.deepEqual(main.sampleDepthWorld(x+.5,y+.5),reference.sampleDepthWorld(x+.5,y+.5));
assert.deepEqual(main.coverage,reference.coverage);assert.equal(main.progress,reference.progress);
const afterMelt=rng(),referenceMelt=rng();const next=meltWork({wanted:100,landed:[],hot:[],melts:[]},afterMelt);
for(let i=0;i<100;i++)reference.deposit(hex.spawn(referenceMelt),referenceMelt);main.applyDepositPatch(next.patch);assert.deepEqual(main.coverage,reference.coverage);
const meltsClient=createSnowDepositClient({WorkerClass:FakeWorker,now:()=>0});assert.ok(meltsClient.submit(main,hex.hexes,0,[],[],2,meltJob.melts));
assert.deepEqual(FakeWorker.instance.job.melts,meltJob.melts);FakeWorker.instance.onmessage({data:{computeMs:1,meltMs:.5}});const accepted=meltsClient.take(main,2);assert.ok(accepted.valid);assert.equal(accepted.job.melts.length,2);meltsClient.dispose();
console.log('PASS worker-only melting, fourth-channel parity, subsequent deposition and zero-grain command submission');
