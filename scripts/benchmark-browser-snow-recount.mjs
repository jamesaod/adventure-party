import fs from 'node:fs';import crypto from 'node:crypto';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs';
const meta=JSON.parse(fs.readFileSync('.local/snow-bench.json')),read=n=>fs.readFileSync('.local/snow-bench-'+n+'.bin'),rgba=read('coats'),n=meta.size*meta.size;
const first=new Uint8Array(n),second=new Uint8Array(n),depth=new Uint8Array(n),extra=new Uint8Array(n),limits=new Uint8Array(n*4),rawlimits=read('limits'),exposure=Float32Array.from(read('exposure'),v=>v/255);
for(let i=0;i<n;i++){first[i]=rgba[i*4];second[i]=rgba[i*4+1];depth[i]=rgba[i*4+2];for(let c=0;c<3;c++)limits[i*4+c]=rawlimits[i*3+c];}
const words=n=>{const b=read(n);return new Int32Array(b.buffer,b.byteOffset,b.length/4).slice();};
const k=createSnowCoatCoverage();k.importDepositState({width:meta.size,height:meta.size,bounds:[0,0,meta.size,meta.size],first,second,depth,extra,eligible:new Uint8Array(read('eligible')),missing:[words('missing0'),words('missing1')],rows:[words('rows0'),words('rows1')],stride:meta.stride,limits,exposure,total:meta.total,counts:[meta.total-meta.missing[0],meta.total-meta.missing[1],0],progress:[0,0,0],regions:new Map()});

let start=performance.now();k.applyDepositPatch({indices:[],values:[],total:0,counts:[0,0,0],progress:[0,0,0]});const state=k.exportDepositState();console.log(JSON.stringify({stage:'Original browser coverage recount on retained 4096 field',ms:performance.now()-start,total:state.total,missing:[state.total-state.counts[0],state.total-state.counts[1]]}));
