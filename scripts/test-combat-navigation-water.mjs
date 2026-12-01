import assert from 'node:assert/strict';
import {createStreamField} from '../js/combat-stream-field.mjs';
import {buildNavigationWater,navigationEdgeDepth,navigationIndoor} from '../js/combat-navigation-water.mjs';
const dirs=[{x:1,y:0},{x:0,y:1},{x:-1,y:1},{x:-1,y:0},{x:0,y:-1},{x:1,y:-1}],field=createStreamField({size:64});field.configure([{x:0,y:-40},{x:0,y:40}],{enabled:true});
const spaces=[{environment:'indoor',polygon:[{x:-40,y:-30},{x:50,y:-30},{x:50,y:30},{x:-40,y:30}]},{environment:'outdoor',polygon:[{x:0,y:0},{x:10,y:0},{x:10,y:10},{x:0,y:10}]}];
const snapshot={field:{data:field.data,size:field.size,bounds:field.bounds,enabled:true},minX:-8,maxX:8,minY:-8,maxY:8,hexW:64,hexRow:32,dirs,spaces};
const grid=buildNavigationWater(snapshot);let checks=0;
for(const offsets of [[{x:0,y:0}],[{x:0,y:0},{x:1,y:0}],[{x:0,y:0},...dirs]])for(let x=-5;x<=5;x++)for(let y=-5;y<=5;y++)for(const d of dirs){
 let expected=0;for(const offset of offsets)for(let i=0;i<=8;i++){const t=i/8,hx=x+d.x*t+offset.x,hy=y+d.y*t+offset.y,p={x:hx*64+hy*32,y:hy*32};if(navigationIndoor(p,spaces))continue;expected=Math.max(expected,field.sample(p.x/(128/3),p.y/((128/3)*.568329)).water||0);}
 const actual=navigationEdgeDepth(grid,{x,y},{x:x+d.x,y:y+d.y},offsets);assert.equal(actual,expected);for(const height of [.2,.5,1,1.8,4]){const cost=depth=>depth/height>=1?Infinity:depth/height>=.8?3:depth/height>=.5?2:depth/height>=.25?1.5:1;assert.equal(cost(actual),cost(expected));}checks++;
}
assert.equal(navigationIndoor({x:5,y:5},spaces),false);assert.equal(navigationIndoor({x:-10,y:0},spaces),true);
assert.equal(navigationEdgeDepth(grid,{x:99,y:0},{x:100,y:0},[{x:0,y:0}]),null);assert.equal(navigationEdgeDepth(grid,{x:0,y:0},{x:2,y:0},[{x:0,y:0}]),null);
console.log('PASS',checks,'exact edge comparisons, footprint offsets, height thresholds, indoor priority and unsupported-query fallback');
