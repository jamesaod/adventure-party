import assert from 'node:assert/strict';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs';
import {adjustNativeCoats} from './godotjs-battlefield/snow_native_adjust.mjs';
function field(){const n=16,k=createSnowCoatCoverage(),limits=new Uint8Array(n*4);for(let i=0;i<n;i++){limits[i*4]=255;limits[i*4+1]=i%3?255:40;limits[i*4+2]=i%3?255:0;}
 k.importDepositState({width:4,height:4,bounds:[0,0,4,4],first:new Uint8Array(n),second:new Uint8Array(n),depth:new Uint8Array(n),extra:new Uint8Array(n),eligible:Uint8Array.from({length:n},(_,i)=>i!==15?1:0),limits,exposure:Float32Array.from({length:n},(_,i)=>[0,.25,.5,1][i%4]),missing:[new Uint32Array(4),new Uint32Array(4)],rows:[new Int32Array(5),new Int32Array(5)],stride:1,total:0,counts:[0,0,0],progress:[0,0,0],regions:new Map()});return k;}
for(const sequence of [[.5,.5,-.5],[3,-.5,1,-2],[5,-5,.5],[.1,.1,.1,-.1]]){const a=field(),b=field();let expected;for(const v of sequence)expected=a.adjustDepth(v,true).data;assert.deepEqual(b.adjustDepth(sequence,true).data,expected,'Batched controls changed ordered clamp/encoding');}
const k=field(),rgba=Uint8Array.from({length:64},(_,i)=>i%4===3?123:0);
let r=adjustNativeCoats(k,[2],rgba);for(let i=0;i<16;i++){assert.equal(r.data[i*4+3],123);if(i%4===0||i===15)assert.deepEqual([...r.data.slice(i*4,i*4+3)],[0,0,0]);}
const s=k.exportDepositState(),before=r.data.slice();s.exposure.fill(1);assert.deepEqual(k.sampleWorld(.5,.5),[0,0,0]);r=adjustNativeCoats(k,[.5],before);assert(r.data[0]>0);s.exposure.fill(0);r=adjustNativeCoats(k,[-3],r.data);for(let i=0;i<16;i++)assert.deepEqual([...r.data.slice(i*4,i*4+3)],[0,0,0]);
console.log('NATIVE_SHELTERED_SNOW_PASS ordered batches, limits, partial/full shelter, exclusion, compaction, canopy removal and subtraction');

// The bulk CPU mirror and sparse GPU patch must agree, preserving current cuts.
const {mergeNativeDeposit}=await import('./godotjs-battlefield/snow_native_mirror.mjs');
const original=Uint32Array.from({length:1024},(_,i)=>((i%256)<<24)|0x123456),patch=Uint32Array.from([0,0xabcdef,3,0xffffff,1023,0,3,0x765432]);
const expected=original.slice();for(let j=0;j<patch.length;j+=2)expected[patch[j]]=(expected[patch[j]]&0xff000000)|patch[j+1];
const merged=new Uint32Array(mergeNativeDeposit(original.buffer,patch));assert.deepEqual(merged.slice(0,original.length),expected);
const gpu=original.slice();for(let j=original.length;j<merged.length;j+=2)gpu[merged[j]]=merged[j+1];assert.deepEqual(gpu,expected);
assert.equal(original[3]&0xffffff,0x123456,'Mirror mutated the request snapshot');
console.log('NATIVE_SNOW_MIRROR_PASS full mirror, sparse GPU patch, duplicate indices and alpha preservation');
