// Original coat encoder, with deposition-time shelter gating enabled explicitly.
export function adjustNativeCoats(kernel,layers,rgba){
 const start=Date.now(),{data}=kernel.adjustDepth(layers,true);
 // The native fourth channel stores compaction, not the browser's extra height.
 for(let i=3;i<data.length;i+=4)data[i]=rgba[i];
 const state=kernel.exportDepositState();
 return {data,meta:{full:true,depth_encode_ms:Date.now()-start,total:state.total,missing:[state.total-state.counts[0],state.total-state.counts[1]],progress:state.progress.reduce((a,b)=>a+b,0)}};
}
