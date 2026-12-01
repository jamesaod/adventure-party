import assert from 'node:assert/strict';
import {createHexSnow} from '../js/combat-snow-state.mjs';
import {createSnowCoatCoverage} from '../js/combat-snow-coats.mjs';
const ground=createHexSnow();ground.update([{grass:true,snowEligible:1,snowHex:'0,0',points:[{x:0,y:0},{x:32,y:0},{x:32,y:16},{x:0,y:16}]}]);
const coats=createSnowCoatCoverage();coats.configure([0,0,32,16],32,16,ground.hexes);
const source={revision:1,level:0,threshold:(x,y)=>x>=4&&x<8&&y>=3&&y<5?.04:Infinity};
coats.restrictWater(source);const initial=coats.takeAccumulationLimits();assert(initial.full);assert.deepEqual(initial.data,coats.accumulationLimits.data);assert.equal(coats.takeAccumulationLimits(),null);
source.level=.08;coats.restrictWater(source);const changed=coats.takeAccumulationLimits();assert.strictEqual(changed.data,initial.data);assert.equal(changed.full,false);assert.deepEqual(changed.rect,{x:4,y:3,width:4,height:2});assert.equal(changed.rows.reduce((n,r)=>n+r.count,0),32);assert.deepEqual(changed.data,coats.accumulationLimits.data);
assert.equal(coats.restrictWater(source),false);assert.equal(coats.takeAccumulationLimits(),null);
coats.fill();source.level=0;coats.restrictWater(source);const receded=coats.takeAccumulationLimits();assert.strictEqual(receded.data,initial.data);assert.deepEqual(receded.data,coats.accumulationLimits.data);assert.equal(coats.sample(5,4).first,0,'Receding water exposes bare ground');
// Pending rain changes coalesce before the first snowfall consumes the mask.
source.level=.08;coats.restrictWater(source);source.level=0;coats.restrictWater(source);assert.deepEqual(coats.takeAccumulationLimits().data,coats.accumulationLimits.data);
source.revision++;source.snowLimit=(x)=>x<12?.001:1;coats.restrictWater(source);const shore=coats.takeAccumulationLimits();assert(shore.full);assert.deepEqual(shore.data,coats.accumulationLimits.data);
coats.configure([0,0,32,16],64,32,ground.hexes);coats.restrictWater(source);const resized=coats.takeAccumulationLimits();assert(resized.full);assert.equal(resized.data.length,64*32*4);assert.deepEqual(resized.data,coats.accumulationLimits.data);
console.log('PASS retained water mask: exact legacy bytes, dirty rows, coalescing, receding water, shoreline limits and resize');
