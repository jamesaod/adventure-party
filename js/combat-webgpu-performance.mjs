// Sample the original combat categories with native render-pass timestamps.
// Readbacks are asynchronous and bounded; no frame waits for GPU completion.
export function createNativeGpuPerformance(renderer,device,{sampleEvery=15,maxPending=2,maxPasses=512}={}){
 const backend=renderer.backend,original=backend.initTimestampQuery;
 let supported=device.features.has('timestamp-query'),disposed=false,lost=false,frame=0,current=null,category=null,history=[],failure=null;
 const slots=new Set(),pending=new Set();
 const release=slot=>{if(slot.released)return;slot.released=true;slot.querySet.destroy();slot.resolve.destroy();slot.read.destroy();slots.delete(slot);};
 const reset=()=>{current=null;category=null;history=[];frame=0;for(const slot of slots)release(slot);pending.clear();};
 const create=()=>{const bytes=maxPasses*16;const slot={querySet:device.createQuerySet({type:'timestamp',count:maxPasses*2}),resolve:device.createBuffer({size:bytes,usage:GPUBufferUsage.QUERY_RESOLVE|GPUBufferUsage.COPY_SRC}),read:device.createBuffer({size:bytes,usage:GPUBufferUsage.COPY_DST|GPUBufferUsage.MAP_READ}),names:[],released:false};slots.add(slot);return slot;};
 backend.initTimestampQuery=function(type,uid,descriptor){
  // Three reuses descriptors. Never leave a prior frame's query set attached.
  delete descriptor.timestampWrites;
  if(!supported||disposed||lost||!current||!category||type!=='render')return;
  if(current.names.length>=maxPasses){current.overflow=true;return;}
  const index=current.names.length*2;current.names.push(category);
  descriptor.timestampWrites={querySet:current.querySet,beginningOfPassWriteIndex:index,endOfPassWriteIndex:index+1};
 };
 function finish(){const slot=current;current=null;category=null;if(!slot)return;if(!slot.names.length||slot.overflow){release(slot);return;}
  pending.add(slot);const bytes=slot.names.length*16,encoder=device.createCommandEncoder();encoder.resolveQuerySet(slot.querySet,0,slot.names.length*2,slot.resolve,0);encoder.copyBufferToBuffer(slot.resolve,0,slot.read,0,bytes);device.queue.submit([encoder.finish()]);
  slot.read.mapAsync(GPUMapMode.READ,0,bytes).then(()=>{if(disposed||lost||slot.released)return;const values=new BigUint64Array(slot.read.getMappedRange(0,bytes)),times={};for(let i=0;i<slot.names.length;i++){const delta=values[i*2+1]-values[i*2];if(delta<0n)throw Error('Invalid GPU timestamp interval');times[slot.names[i]]=(times[slot.names[i]]||0)+Number(delta)/1e6;}slot.read.unmap();history.push(times);if(history.length>30)history.shift();}).catch(error=>{if(!disposed&&!lost){supported=false;failure=String(error.message||error);history=[];}}).finally(()=>{pending.delete(slot);release(slot);});
 }
 return {
  begin(){if(current)finish();if(!supported||disposed||lost||++frame%sampleEvery!==0||pending.size>=maxPending)return;current=create();},
  measure(name,fn){const previous=category;if(!previous)category=name;try{return fn();}finally{category=previous;}},
  end:finish,
  snapshot(){const times={};for(const row of history)for(const [name,value]of Object.entries(row))times[name]=(times[name]||0)+value/history.length;return {supported:supported&&!disposed&&!lost,samples:history.length,times,...(failure?{reason:failure}:{})};},
  contextLost(){lost=true;reset();},
  contextRestored(){/* A lost native device must be recreated by the renderer owner. */},
  dispose(){if(disposed)return;disposed=true;backend.initTimestampQuery=original;reset();}
 };
}
