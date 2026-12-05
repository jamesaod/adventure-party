import fs from 'node:fs';import crypto from 'node:crypto';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs';
const meta=JSON.parse(fs.readFileSync('.local/snow-bench.json')),read=n=>fs.readFileSync('.local/snow-bench-'+n+'.bin'),rgba=read('coats'),n=meta.size*meta.size;
const first=new Uint8Array(n),second=new Uint8Array(n),depth=new Uint8Array(n),extra=new Uint8Array(n),limits=new Uint8Array(n*4),rawlimits=read('limits'),exposure=Float32Array.from(read('exposure'),v=>v/255);
for(let i=0;i<n;i++){first[i]=rgba[i*4];second[i]=rgba[i*4+1];depth[i]=rgba[i*4+2];for(let c=0;c<3;c++)limits[i*4+c]=rawlimits[i*3+c];}
const words=n=>{const b=read(n);return new Int32Array(b.buffer,b.byteOffset,b.length/4).slice();};
const k=createSnowCoatCoverage();k.importDepositState({width:meta.size,height:meta.size,bounds:[0,0,meta.size,meta.size],first,second,depth,extra,eligible:new Uint8Array(read('eligible')),missing:[words('missing0'),words('missing1')],rows:[words('rows0'),words('rows1')],stride:meta.stride,limits,exposure,total:meta.total,counts:[meta.total-meta.missing[0],meta.total-meta.missing[1],0],progress:[0,0,0],regions:new Map()});
let seed=8276;const random=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
k.beginDepositPatch();let t=performance.now();
for(let j=0;j<131072;j++){const i=j*104729%n;k.deposit({x:i%meta.size+.5,y:Math.floor(i/meta.size)+.5},random);}
const loop=performance.now()-t;t=performance.now();const patch=k.takeDepositPatch(),pack=performance.now()-t;
const out=Buffer.alloc(n*4);for(let i=0;i<n;i++){out[i*4]=first[i];out[i*4+1]=second[i];out[i*4+2]=depth[i];out[i*4+3]=extra[i];}
console.log(JSON.stringify({engine:'Original browser module / Node V8',deposits:131072,loop_ms:loop,pack_ms:pack,bytes:patch.indices.byteLength+patch.values.byteLength,hash:crypto.createHash('sha256').update(out).digest('hex')}));
