import {createSnowCoatCoverage} from './combat-snow-coats.mjs?v=natural-ac1';
import {sampleSnowGround} from './combat-snow-state.mjs?v=water1';

// The worker owns grain indexes and applies ordered melt batches. No DOM or WebGL.
export function createSnowDepositExecutor(){
 const coats=createSnowCoatCoverage();let cells=[],area=0;
 return (job,random=Math.random)=>{
  if(job.state){coats.importDepositState(job.state);area=0;cells=job.cells.map(cell=>({cell,end:area+=cell.area}));}
  const spawn=()=>{if(!area)return null;const pick=random()*area;let lo=0,hi=cells.length-1;while(lo<hi){const mid=(lo+hi)>>1;if(pick<cells[mid].end)hi=mid;else lo=mid+1;}const {cell}=cells[lo];return {...sampleSnowGround(cell,random),hex:cell.key};};
  const positions=new Float32Array(job.wanted*3),layers=new Float32Array(job.wanted*2),hot=new Set(job.hot),warm=[],warmHexes=new Set();
  const landed=job.landed.slice();coats.beginDepositPatch();let count=0;
  const meltStart=performance.now();let feathered=false;
  for(const op of job.melts||[]){if(op.type==='feather'){coats.featherMelt(op.keys,op.radius,op.squash,{pack:false});feathered=true;}else coats.melt(op.keys,op.amount);}
  // This texture rectangle represents field operations BEFORE new deposits.
  const field=feathered?coats.packChangedField():null;
  const meltMs=performance.now()-meltStart,beforeDepositProgress=coats.progress;
  for(;count<job.wanted;count++){
   const point=landed.length?{...landed.pop(),landed:true}:spawn();if(!point)break;
   let p;if(hot.has(point.hex)){if(warm.length<512&&!warmHexes.has(point.hex)){warm.push(point);warmHexes.add(point.hex);}p={...point,size:1,layer:-1};}else p=coats.deposit(hot.size?{...point,landed:true}:point,random);
   if(!p)break;
   positions.set([p.x,p.y,p.size||4.2+random()*2.8],count*3);layers.set([p.brush||0,p.layer||0],count*2);
  }
  return {count,positions,layers,field,meltMs,beforeDepositProgress,patch:coats.takeDepositPatch(),warm,remainingLanded:landed};
 };
}
if(typeof WorkerGlobalScope!=='undefined'&&globalThis instanceof WorkerGlobalScope){
 const execute=createSnowDepositExecutor();
 onmessage=({data})=>{try{const start=performance.now(),result=execute(data);postMessage({...result,computeMs:performance.now()-start},[result.positions.buffer,result.layers.buffer,result.patch.indices.buffer,result.patch.values.buffer,...(result.field?[result.field.data.buffer]:[])]);}catch(error){postMessage({error:error.stack||String(error)});}};
}
