import {runtimeWorkerUrl} from './runtime-worker-url.mjs';
export function createCoverPlacementClient({accept,WorkerClass=globalThis.Worker,enabled=typeof document!=='undefined',now=()=>performance.now()}={}){
 let worker=null,generation=0,active=null,timer=null;const queue=new Map();
 const stats={name:'Grass preparation',state:'unavailable',jobs:0,computeMs:0,roundTripMs:0,applyMs:0,pending:0,error:null};
 const registry=globalThis.adventurePartyWorkerPerformance??=new Set();
 const fail=error=>{clearTimeout(timer);worker?.terminate();worker=null;active=null;queue.clear();stats.pending=0;stats.state='fallback';stats.error=String(error);};
 function pump(){if(!worker||active||!queue.size)return;const [key,data]=queue.entries().next().value;queue.delete(key);active={key,generation,started:now()};stats.pending=queue.size+1;stats.state='running';timer=setTimeout(()=>fail('Grass preparation timed out'),10000);try{worker.postMessage({...data,key,generation});}catch(error){fail(error);}}
 if(enabled&&WorkerClass){try{
  worker=new WorkerClass(runtimeWorkerUrl('./combat-cover-placement-worker.mjs',import.meta.url),{type:'module',name:'Combat grass preparation'});registry.add(stats);stats.state='idle';
  worker.onerror=e=>{e.preventDefault?.();fail(e.message);};
  worker.onmessage=({data})=>{if(!active)return;clearTimeout(timer);if(data.error){fail(data.error);return;}
   if(data.generation===generation&&data.key===active.key){stats.computeMs=data.computeMs;stats.roundTripMs=now()-active.started;const start=now();accept(data.key,data.items);stats.applyMs=now()-start;stats.jobs++;}
   active=null;stats.pending=queue.size;stats.state='idle';pump();
  };
 }catch(error){fail(error);}}
 return {stats,get available(){return !!worker;},get full(){return queue.size+(active?1:0)>=16;},
  submit(key,face,tuning){if(!worker||this.full||queue.has(key)||active?.key===key)return false;
   queue.set(key,{face:{grass:face.grass,snowEligible:face.snowEligible,grassUnit:face.grassUnit,grassSquash:face.grassSquash,points:face.points.map(p=>({x:p.x,y:p.y}))},tuning:{tufts:tuning.tufts,canopyEnabled:tuning.canopyEnabled,fastGroundCover:tuning.fastGroundCover}});stats.pending=queue.size+(active?1:0);pump();return true;
  },
  reset(){generation++;queue.clear();stats.pending=active?1:0;},
  dispose(){clearTimeout(timer);worker?.terminate();worker=null;active=null;queue.clear();registry.delete(stats);}
 };
}
