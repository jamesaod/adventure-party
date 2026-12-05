import {createSnowCoatCoverage} from '../../../js/combat-snow-coats.mjs';
export function create(size=4096){
 const n=size*size,k=createSnowCoatCoverage();
 const state={width:size,height:size,bounds:[0,0,size,size],first:new Uint8Array(n),second:new Uint8Array(n),depth:new Uint8Array(n),extra:new Uint8Array(n),eligible:new Uint8Array(n).fill(1),missing:[new Uint32Array(size*Math.ceil(size/32)),new Uint32Array(size*Math.ceil(size/32))],rows:[new Int32Array(size+1),new Int32Array(size+1)],stride:Math.ceil(size/32),limits:new Uint8Array(n*4).fill(255),exposure:new Float32Array(n).fill(1),total:0,counts:[0,0,0],progress:[0,0,0],regions:new Map()};
 k.importDepositState(state);k.applyDepositPatch({indices:[],values:[],total:0,counts:[0,0,0],progress:[0,0,0]});
 let seed=8276; const random=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
return {step(count){const start=Date.now();k.beginDepositPatch();for(let j=0;j<count;j++){const i=Math.floor(random()*n);k.deposit({x:i%size+.5,y:Math.floor(i/size)+.5},random);}const loop=Date.now()-start;const patch=k.takeDepositPatch();const bytes=new Uint8Array(n*4);for(let i=0;i<n;i++){bytes[i*4]=state.first[i];bytes[i*4+1]=state.second[i];bytes[i*4+2]=state.depth[i];bytes[i*4+3]=i%251;}return {bytes,loop,pack:Date.now()-start-loop,changed:patch.indices.length,counts:patch.counts};}};
}