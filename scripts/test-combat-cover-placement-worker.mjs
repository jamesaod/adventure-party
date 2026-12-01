import assert from 'node:assert/strict';
import {coverPlacements,finishCoverPlacements} from '../js/combat-cover-placement.mjs';
import {createCoverPlacementClient} from '../js/combat-cover-placement-client.mjs';
const face={grass:true,snowEligible:1,grassUnit:32,grassSquash:.6,points:[{x:-30,y:-20},{x:34,y:-20},{x:34,y:22},{x:-30,y:22}]};
for(const canopyEnabled of [false,true])for(const fastGroundCover of [false,true]){
 const settings={canopyEnabled,fastGroundCover,tufts:3},tuning={...settings,groundWater:(x,y)=>x<0&&y<0?.1:0,grassCoverage:(x,y)=>(Math.sin(x*.03+y*.04)+1)/2,groundElevation:(x,y)=>x*.1-y*.05};
 assert.deepEqual(finishCoverPlacements(coverPlacements(face,settings),tuning),coverPlacements(face,tuning));
}
class FakeWorker{static instance;constructor(){FakeWorker.instance=this;}postMessage(data){this.data=data;}terminate(){this.stopped=true;}}
const accepted=[],client=createCoverPlacementClient({enabled:true,WorkerClass:FakeWorker,accept:(...args)=>accepted.push(args)});
client.submit('old',face,{});const stale=FakeWorker.instance.data;client.reset();client.submit('new',face,{});
FakeWorker.instance.onmessage({data:{...stale,items:[],computeMs:1}});assert.equal(accepted.length,0);
const fresh=FakeWorker.instance.data;FakeWorker.instance.onmessage({data:{...fresh,items:[1],computeMs:1}});assert.deepEqual(accepted,[['new',[1]]]);
for(let i=0;i<30;i++)client.submit('f'+i,face,{});assert.equal(client.full,true);assert.equal(client.submit('extra',face,{}),false);
FakeWorker.instance.onerror({message:'test failure'});assert.equal(client.available,false);assert.equal(client.stats.state,'fallback');client.dispose();assert.equal(globalThis.adventurePartyWorkerPerformance.size,0);
console.log('PASS grass worker candidates match original water/coverage/elevation filters; stale generation rejection, queue bound, failure and disposal');
