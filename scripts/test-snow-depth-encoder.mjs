// Golden captured from DEV-JS-24.8 before encoder optimization. No renderer approximation.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {pathToFileURL} from 'node:url';
const {createSnowCoatCoverage}=await import(process.argv[2]?pathToFileURL(process.argv[2]):'../js/combat-snow-coats.mjs');
let seed=8276;const random=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296);
const width=97,height=61,n=width*height,k=createSnowCoatCoverage(),limits=new Uint8Array(n*4),eligible=new Uint8Array(n),exposure=new Float32Array(n),fields=Array.from({length:4},()=>new Uint8Array(n));
for(let i=0;i<n;i++){eligible[i]=random()>.1?1:0;exposure[i]=[0,.25,.5,1][i%4];for(let c=0;c<4;c++){const cap=Math.floor(random()*256);limits[i*4+c]=cap;fields[c][i]=eligible[i]?Math.floor(random()*(cap+1)):0;}}
k.importDepositState({width,height,bounds:[0,0,width,height],first:fields[0],second:fields[1],depth:fields[2],extra:fields[3],eligible,limits,exposure,missing:[new Uint32Array(height*Math.ceil(width/32)),new Uint32Array(height*Math.ceil(width/32))],rows:[new Int32Array(height+1),new Int32Array(height+1)],stride:Math.ceil(width/32),total:0,counts:[0,0,0],progress:[0,0,0],regions:new Map()});
const hash=createHash('sha256');
for(let pass=0;pass<24;pass++){
 if(pass===8)exposure.fill(1);if(pass===16)exposure.fill(0);
 const changes=[[.5,-.5],[.1,.1,-.1],[3,-.5,1,-2],[-6],[.5],[0],[]][pass%7];
 const result=k.adjustDepth(changes,pass%3!==0);hash.update(result.data);
 // Subsequent grains also exercise the rebuilt missing-texel/Fenwick index.
 for(let j=0;j<100;j++)k.deposit({x:random()*width,y:random()*height},random);
 const s=k.exportDepositState();for(const a of [s.first,s.second,s.depth,s.extra,...s.missing,...s.rows])hash.update(Buffer.from(a.buffer,a.byteOffset,a.byteLength));
 hash.update(JSON.stringify([s.total,s.counts,s.progress]));
}
const digest=hash.digest('hex');
if(process.argv[2])console.log(digest);else{assert.equal(digest,'ea8d3380ee97995b5d10341ae4c29cb3abe56cdd85b746765cd5f52fa0e203c5');console.log('SNOW_DEPTH_ENCODER_PASS original golden coats, fractional edits, shelter, limits, coverage indexes and subsequent grain deposits');}
