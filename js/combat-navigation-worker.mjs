import {planNavigation} from './combat-navigation-search.mjs';
const plans=new Map();
const queryKey=q=>`${q.candidate}:${q.node.x},${q.node.y},${q.node.facingHex??''}`;
function advancePlan(id,answer){try{
 const job=plans.get(id);if(!job)return;const started=performance.now();
 if(Array.isArray(answer)){for(const [key,value] of answer)job.cache.set(key,value);answer=job.cache.get(queryKey(job.query));}
 for(;;){const step=job.generator.next(answer);
  if(step.done){plans.delete(id);postMessage({plan:'done',id,result:step.value,computeMs:(job.computeMs||0)+performance.now()-started});return;}
  job.query=step.value;
  if(job.candidate!==step.value.candidate){job.cache.clear();job.candidate=step.value.candidate;}
  const reset=job.cache.size>8192;if(reset)job.cache.clear();
  if(job.positionOnly&&job.cache.has(queryKey(step.value))){answer=job.cache.get(queryKey(step.value));continue;}
  job.computeMs=(job.computeMs||0)+performance.now()-started;postMessage({plan:'query',id,query:step.value,reset});return;
 }
}catch(error){plans.delete(id);postMessage({plan:'error',id,error:String(error)});}}
import {buildNavigationWater} from './combat-navigation-water.mjs';
onmessage=({data})=>{if(data.plan){if(data.plan==='cancel')plans.delete(data.id);else {if(data.plan==='start')plans.set(data.id,{generator:planNavigation(data.spec),positionOnly:data.spec.positionOnly,cache:new Map()});advancePlan(data.id,data.answer);}return;}try{const start=performance.now(),grid=buildNavigationWater(data.snapshot);postMessage({epoch:data.epoch,grid,computeMs:performance.now()-start},[grid.depths.buffer]);}catch(error){postMessage({epoch:data.epoch,error:String(error)});}};

postMessage({ready:true});
