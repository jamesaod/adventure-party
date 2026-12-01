import {runtimeWorkerUrl} from './runtime-worker-url.mjs';
import {navigationEdgeDepth} from './combat-navigation-water.mjs';
export function createNavigationClient({WorkerClass=globalThis.Worker,now=()=>performance.now()}={}){
 let worker=null,identity=null,grid=null,epoch=0,started=0,closed=false,timer=null;
 const stats={name:'Navigation water field',state:WorkerClass?'idle':'unavailable',jobs:0,computeMs:0,roundTripMs:0,applyMs:0,hits:0,fallbacks:0,discarded:0,bytes:0,error:null};
 const registry=globalThis.adventurePartyWorkerPerformance??=new Set();registry.add(stats);
 const stop=()=>{clearTimeout(timer);timer=null;worker?.terminate();worker=null;};
 const fail=error=>{stop();grid=null;stats.state='fallback';stats.error=String(error);};
 function prepare(key,snapshot){
  if(closed)return;
  if(identity&&key.length===identity.length&&key.every((v,i)=>Object.is(v,identity[i])))return;
  identity=key;grid=null;epoch++;stop();stats.bytes=0;
  if(!WorkerClass){stats.state='unavailable';return;}
  try{worker=new WorkerClass(runtimeWorkerUrl('./combat-navigation-worker.mjs',import.meta.url),{type:'module',name:'Shared navigation water field'});const mine=epoch,job=snapshot();let sent=false;
   worker.onerror=e=>{e.preventDefault?.();if(mine===epoch)fail(e.message||'Navigation worker failed');};
   worker.onmessage=({data})=>{if(data.ready){if(closed||mine!==epoch||sent)return;sent=true;clearTimeout(timer);started=now();try{worker.postMessage({epoch:mine,snapshot:job},[job.field.data.buffer]);}catch(error){fail(error);return;}timer=setTimeout(()=>{if(mine===epoch)fail('Navigation worker timed out');},10000);return;}if(closed||data.epoch!==epoch||mine!==epoch){stats.discarded++;return;}if(data.error){fail(data.error);return;}grid=data.grid;stats.computeMs=data.computeMs;stats.roundTripMs=now()-started;stats.jobs++;stats.bytes=grid.depths.byteLength;stats.evaluatedEdges=grid.evaluatedEdges;stats.state='ready';clearTimeout(timer);timer=null;};
   started=now();stats.state='running';timer=setTimeout(()=>{if(mine===epoch)fail('Navigation worker startup timed out');},30000);
  }catch(error){fail(error);}
 }
 return {stats,prepare,depth(from,to,offsets){const result=navigationEdgeDepth(grid,from,to,offsets);if(result===null)stats.fallbacks++;else stats.hits++;return result;},dispose(){closed=true;epoch++;stop();grid=null;identity=null;stats.state='disposed';registry.delete(stats);}};
}
