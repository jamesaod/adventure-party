import {runtimeWorkerUrl} from './runtime-worker-url.mjs';
import {planNavigation} from './combat-navigation-search.mjs';
// One planner for every unit, with bounded lifetime and no retained unit/scene references.
export function createNavigationPlanner({WorkerClass=globalThis.Worker}={}){
 let worker=null,serial=0,closed=false,unavailable=!WorkerClass;
 const pending=new Map(),stats={name:'Navigation planning',state:'idle',jobs:0,queries:0,cancelled:0,fallbacks:0,roundTripMs:0,ruleMs:0,lastRuleMs:0,maxRuleBatchMs:0,computeMs:0,error:null};
 const registry=globalThis.adventurePartyWorkerPerformance??=new Set();registry.add(stats);
 function finish(id,value,error=null){const job=pending.get(id);if(!job)return;clearTimeout(job.timer);pending.delete(id);stats.roundTripMs=performance.now()-job.start;stats.lastRuleMs=job.ruleMs;stats.maxRuleBatchMs=job.maxBatchMs;stats.state=pending.size?'running':unavailable?'fallback':'idle';if(error)job.reject(error);else job.resolve(value);}
 async function fallback(id){const job=pending.get(id);if(!job)return;stats.fallbacks++;const generator=planNavigation(job.spec);let answer,iteration=0,sliceStart=performance.now();
  try{while(pending.has(id)){if(!job.valid()){stats.cancelled++;finish(id,null);return;}const step=generator.next(answer);if(step.done){finish(id,job.valid()?step.value:null);return;}
   const t=performance.now();answer=job.evaluate(step.value);{const elapsed=performance.now()-t;stats.ruleMs+=elapsed;job.ruleMs+=elapsed;job.maxBatchMs=Math.max(job.maxBatchMs,elapsed);}
   if(++iteration%16===0||performance.now()-sliceStart>=4){await new Promise(resolve=>setTimeout(resolve,0));sliceStart=performance.now();}
  }}catch(error){stats.error=String(error);finish(id,null,error);}
 }
 function fail(error){stats.error=String(error);worker?.terminate();worker=null;unavailable=true;for(const id of pending.keys()){clearTimeout(pending.get(id).timer);void fallback(id);}}
 function ensure(){if(worker||!WorkerClass||unavailable)return;worker=new WorkerClass(runtimeWorkerUrl('./combat-navigation-worker.mjs',import.meta.url),{type:'module',name:'Shared unit navigation'});
  const mine=worker;
  worker.onerror=e=>{e.preventDefault?.();if(worker!==mine)return;fail(e.message||'Navigation worker failed');};
  worker.onmessage=({data})=>{if(worker!==mine||!data.plan)return;const job=pending.get(data.id);if(!job)return;
   if(!job.valid()){stats.cancelled++;worker.postMessage({plan:'cancel',id:data.id});finish(data.id,null);return;}
   if(data.plan==='error'){fail(data.error);return;}
   if(data.plan==='done'){stats.computeMs=data.computeMs||0;stats.jobs++;finish(data.id,data.result);return;}
   if(data.plan==='query'){try{const t=performance.now();let answer;
    if(job.spec.positionOnly){
     if(data.reset||job.candidate!==data.query.candidate){job.cached.clear();job.candidate=data.query.candidate;}
     const queue=[data.query],batch=[],queued=new Set(),key=q=>`${q.candidate}:${q.node.x},${q.node.y},${q.node.facingHex??''}`;
     for(let cursor=0;cursor<queue.length&&batch.length<128&&(batch.length===0||performance.now()-t<4);cursor++){
      const query=queue[cursor],id=key(query);if(job.cached.has(id)||queued.has(id))continue;queued.add(id);
      const result=job.evaluate({...query,node:{...query.node,steps:0,cost:0},expand:true});batch.push([id,result]);job.cached.add(id);
      for(const edge of result.edges||[])queue.push({candidate:query.candidate,node:edge.node,expand:true});
     }
     answer=batch;
    }else answer=job.evaluate(data.query);
    {const elapsed=performance.now()-t;stats.ruleMs+=elapsed;job.ruleMs+=elapsed;job.maxBatchMs=Math.max(job.maxBatchMs,elapsed);}stats.queries++;worker.postMessage({plan:'answer',id:data.id,answer});}catch(error){worker.postMessage({plan:'cancel',id:data.id});stats.error=String(error);finish(data.id,null);}}
  };
 }
 return {stats,run(spec,evaluate,valid=()=>true){if(closed)return Promise.resolve(null);const id=++serial;
  return new Promise((resolve,reject)=>{const job={spec,evaluate,valid,resolve,reject,start:performance.now(),timer:null,cached:new Set(),ruleMs:0,maxBatchMs:0};pending.set(id,job);stats.state='running';
   try{ensure();if(worker){job.timer=setTimeout(()=>fail('Navigation planning timeout'),30000);worker.postMessage({plan:'start',id,spec});}else void fallback(id);}catch(error){fail(error);}
  });
 },dispose(){closed=true;worker?.terminate();worker=null;unavailable=true;for(const id of pending.keys())finish(id,null);stats.state='disposed';registry.delete(stats);}};
}
