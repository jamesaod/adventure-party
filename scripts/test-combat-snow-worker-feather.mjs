import assert from 'node:assert/strict';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs?v=natural-ac1';
import {createHexSnow} from '../js/combat-snow-state.mjs?v=water1';
import {createSnowDepositExecutor} from '../js/combat-snow-deposit-worker.mjs';
const ground=createHexSnow();ground.update([0,1,2,3].map(x=>({snowHex:x+',0',snowEligible:1,points:[{x,y:0},{x:x+1,y:0},{x:x+1,y:1},{x,y:1}]})));
const main=createSnowCoatCoverage(),reference=createSnowCoatCoverage();for(const c of [main,reference]){c.configure([0,0,4,1],256,64,ground.hexes);c.adjustDepth(6);}
const execute=createSnowDepositExecutor();
const ops=[{keys:['0,0'],amount:1},{type:'feather',keys:['0,0'],radius:.4,squash:.73},{keys:['1,0'],amount:.25}];
const job={state:structuredClone(main.exportDepositState()),cells:[...ground.hexes.values()],wanted:0,landed:[],hot:[],melts:ops};
const result=execute(job);for(const op of ops)if(op.type==='feather')reference.featherMelt(op.keys,op.radius,op.squash);else reference.melt(op.keys,op.amount);
main.applyDepositPatch(result.patch);assert.deepEqual(main.coverage,reference.coverage);assert.equal(main.progress,reference.progress);
assert.ok(result.field.data.byteLength<256*64*4);assert.equal(result.field.data.byteLength,result.field.width*result.field.height*4);
for(let y=0;y<64;y++)for(let x=0;x<256;x++)assert.deepEqual(main.sampleDepthWorld((x+.5)/64,(y+.5)/64),reference.sampleDepthWorld((x+.5)/64,(y+.5)/64));
const f=result.field;for(let y=0;y<f.height;y++)for(let x=0;x<f.width;x++)assert.deepEqual([...f.data.slice((y*f.width+x)*4,(y*f.width+x+1)*4)],reference.sampleDepthWorld((x+f.x+.5)/64,(y+f.y+.5)/64).map(v=>Math.round(v*255)));
// A non-origin rectangle must retain its absolute texel location.
const shifted=execute({wanted:0,landed:[],hot:[],melts:[{type:'feather',keys:['3,0'],radius:.25,squash:1}]});
assert.ok(shifted.field.x>0);assert.ok(shifted.field.x+shifted.field.width<=256);
// No affected cells means no texture upload, not a full-field allocation.
const empty=execute({wanted:0,landed:[],hot:[],melts:[{type:'feather',keys:['99,99'],radius:.25,squash:1}]});assert.equal(empty.field,null);
console.log('PASS worker feather/melt order, four-channel field parity, cropped texture bytes, non-origin rectangle and empty edits');
