import {runtimeWorkerUrl} from './runtime-worker-url.mjs';
// One batch in flight. The render loop never waits for the worker.
export function createSnowDepositClient({enabled=true,wake=()=>{},WorkerClass=globalThis.Worker,now=()=>performance.now()}={}){
 let worker=null,job=null,result=null,synced=-1,closed=false;
 const stats={name:'Snow deposition',state:'unavailable',jobs:0,computeMs:0,roundTripMs:0,applyMs:0,discarded:0,pendingGrains:0,meltMs:0,meltOperations:0,error:null};
 const registry=globalThis.adventurePartyWorkerPerformance??=new Set();
 if(enabled&&WorkerClass){try{worker=new WorkerClass(runtimeWorkerUrl('./combat-snow-deposit-worker.mjs',import.meta.url),{type:'module',name:'Combat snow deposition'});stats.state='idle';registry.add(stats);}catch(error){stats.error=String(error);}}
 const fail=error=>{stats.error=String(error);stats.state='fallback';worker?.terminate();worker=null;result={error:stats.error};wake();};
 if(worker){worker.onerror=e=>{e.preventDefault?.();fail(e.message);};worker.onmessage=({data})=>{if(closed||!job)return;if(data.error){fail(data.error);return;}result=data;stats.computeMs=data.computeMs;stats.meltMs=data.meltMs||0;stats.fieldUploadBytes=data.field?.data.byteLength||0;stats.meltOperations+=job.melts.length;stats.roundTripMs=now()-job.started;stats.jobs++;stats.state='ready';wake();};}
 return {stats,get available(){return !!worker;},get busy(){return !!job;},
  submit(coats,cells,wanted,landed,hot,epoch,melts=[]){
   if(!worker||job||(!wanted&&!melts.length))return false;
   const version=coats.mutation,sync=version!==synced;
   job={version,epoch,landed,melts,started:now()};stats.state='running';
   try{worker.postMessage({wanted,landed,hot,melts,...(sync?{state:coats.exportDepositState(),cells:[...cells.values()].map(({area,triangles,key})=>({area,triangles,key}))}:{})});synced=version;}catch(error){fail(error);}
   return true;
  },
  take(coats,epoch){
   if(!job)return null;
   if(!result&&now()-job.started>10000)fail('Snow worker timed out');
   if(!result)return null;
   const completed={job,result,valid:!result.error&&job.version===coats.mutation&&job.epoch===epoch};
   if(!completed.valid){stats.discarded++;synced=-1;}
   job=null;result=null;if(worker)stats.state='idle';return completed;
  },
  dispose(){closed=true;worker?.terminate();worker=null;job=null;result=null;registry.delete(stats);}
 };
}
