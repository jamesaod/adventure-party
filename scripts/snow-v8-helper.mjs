import {adjustNativeCoats} from './godotjs-battlefield/snow_native_adjust.mjs';
import fs from 'node:fs';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs';
// Local prototype: binary framed stdio; stdout is exclusively protocol data.
let k, state, seed=8276;
const random=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
function initialize(m){
 const read=n=>fs.readFileSync(m.prefix+n+'.bin'), n=m.size*m.size, rgba=read('coats'), raw=read('limits');
 const first=new Uint8Array(n),second=new Uint8Array(n),depth=new Uint8Array(n),extra=new Uint8Array(n),limits=new Uint8Array(n*4);
 for(let i=0;i<n;i++){first[i]=rgba[i*4];second[i]=rgba[i*4+1];depth[i]=rgba[i*4+2];for(let c=0;c<3;c++)limits[i*4+c]=raw[i*3+c];}
 k=createSnowCoatCoverage();
 state={width:m.size,height:m.size,bounds:[0,0,m.size,m.size],first,second,depth,extra,eligible:new Uint8Array(read('eligible')),missing:[new Uint32Array(m.size*Math.ceil(m.size/32)),new Uint32Array(m.size*Math.ceil(m.size/32))],rows:[new Int32Array(m.size+1),new Int32Array(m.size+1)],stride:Math.ceil(m.size/32),limits,exposure:Float32Array.from(read('exposure'),v=>v/255),total:0,counts:[0,0,0],progress:[0,0,0],regions:new Map()};
 k.importDepositState(state);k.applyDepositPatch({indices:[],values:[],total:0,counts:[0,0,0],progress:[0,0,0]});state=k.exportDepositState();
 return {ready:true};
}
function deposit(m){
 const start=performance.now();k.beginDepositPatch();
 const landings=m.landings||[], fixed=m.indices;
 for(let j=0;j<m.count;j++){
  let i;
  if(fixed)i=fixed[j];
  else if(j<landings.length)i=landings[landings.length-1-j];
  else {do{i=Math.floor(random()*state.eligible.length);}while(!state.eligible[i]);}
  k.deposit({x:i%state.width+.5,y:Math.floor(i/state.width)+.5,landed:j<landings.length},random);
 }
 const loop_ms=performance.now()-start, p=k.takeDepositPatch(), buffer=Buffer.allocUnsafe(p.indices.length*8);
 for(let j=0;j<p.indices.length;j++){buffer.writeUInt32LE(p.indices[j],j*8);buffer.writeUInt32LE(p.values[j*4]|p.values[j*4+1]<<8|p.values[j*4+2]<<16,j*8+4);}
 return {meta:{total:p.total,missing:[p.total-p.counts[0],p.total-p.counts[1]],progress:p.progress.reduce((a,b)=>a+b,0),loop_ms,total_ms:performance.now()-start},buffer};
}
function reply(meta,buffer=Buffer.alloc(0)){const json=Buffer.from(JSON.stringify(meta)),header=Buffer.alloc(8);header.writeUInt32LE(json.length);header.writeUInt32LE(buffer.length,4);process.stdout.write(header);process.stdout.write(json);if(buffer.length)process.stdout.write(buffer);}
let pending=Buffer.alloc(0);
process.stdin.on('data',chunk=>{pending=Buffer.concat([pending,chunk]);while(pending.length>=4){const length=pending.readUInt32LE();if(pending.length<length+4)break;const input=pending.subarray(4,4+length);pending=pending.subarray(4+length);try{const m=JSON.parse(input);if(m.type==='init')reply(initialize(m));else if(m.type==='depth'){const r=adjustNativeCoats(k,m.layers,fs.readFileSync(m.coats));state=k.exportDepositState();reply(r.meta,Buffer.from(r.data));}else if(m.type==='quit'){process.exit(0);}else {const r=deposit(m);reply(r.meta,r.buffer);}}catch(e){reply({error:e.stack});}}});
process.stdin.on('end',()=>process.exit(0));
