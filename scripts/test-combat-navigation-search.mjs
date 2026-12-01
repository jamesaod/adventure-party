import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {searchNavigation,planNavigation} from '../js/combat-navigation-search.mjs';
const movement=fs.readFileSync(new URL('../js/combat-movement.js',import.meta.url),'utf8'),hazards=fs.readFileSync(new URL('../js/r220-mob-hazard-awareness.js',import.meta.url),'utf8');
const extract=(s,name,next)=>s.slice(s.indexOf('function '+name+'('),s.indexOf('function '+next+'('));
const dirs=[{x:1,y:0},{x:0,y:1},{x:-1,y:1},{x:-1,y:0},{x:0,y:-1},{x:1,y:-1}];
const run=(generator,evaluate)=>{let answer;for(let i=0;i<50000;i++){const step=generator.next(answer);if(step.done)return step.value;answer=evaluate(step.value);}throw Error('Unbounded planner');};
let comparisons=0;
for(let seed=0;seed<24;seed++){
 const unit={id:'unit',facingHex:seed%6},inside=(x,y)=>Math.abs(x)<=3&&Math.abs(y)<=3;
 const blocked=(u,a,b,f)=>!inside(b.x,b.y)||(b.x===1&&b.y===1)||(seed%3===0&&b.x===2)||(f===2&&seed%4===0);
 const water=(u,a,b)=>1+((Math.abs(b.x*7+b.y*3+seed)%4)/2),cost=(u,b,a)=>water(u,a,b)+(b.y===1?4:0);
 const ctx=vm.createContext({console,Date,HEX_DIRS:dirs,key:(x,y)=>`${x},${y}`,inside,unitFootprintDefinition:()=>({rotates:seed%2===0}),facingDirectionIndex:u=>u.facingHex,unitTransitionBlocked:blocked,combatWaterStepCost:water,r220MobStepCost:cost});
 vm.runInContext(extract(movement,'searchRotatingFootprintPath','pathToAdjacent')+extract(hazards,'r220ReconstructPath','r220WeightedPathSearch')+extract(hazards,'r220WeightedPathSearch','r220WeightedPathToAdjacent'),ctx);
 const goal=n=>n.x===2&&n.y===-2,heuristic=n=>Math.abs(n.x-2)+Math.abs(n.y+2),score=n=>heuristic(n);
 for(const mode of ['pose','weighted'])for(const maxSteps of [3,Infinity]){
  const start={x:0,y:0},pose=mode==='pose';
  const expected=pose?ctx.searchRotatingFootprintPath(unit,start,{goal,score,maxSteps}):ctx.r220WeightedPathSearch(unit,start,{goalTest:goal,heuristic,maxSteps});
  const actual=run(searchNavigation({mode,start:{...start,facingHex:unit.facingHex},maxSteps}),({node,expand})=>{
   if(goal(node))return {goal:true};const edges=[];
   if(expand)for(let f=0;f<6;f++){const d=dirs[f],next={x:node.x+d.x,y:node.y+d.y,...(pose?{facingHex:seed%2===0?f:node.facingHex}:{})};if(blocked(unit,node,next,pose?f:undefined))continue;edges.push({node:next,steps:water(unit,node,next),cost:cost(unit,next,node),heuristic:heuristic(next)});}
   return {score:pose?score(node):undefined,edges};
  });
  assert.deepEqual(JSON.parse(JSON.stringify(actual?.path??null)),JSON.parse(JSON.stringify(expected?.path??null)),`route seed=${seed} mode=${mode} budget=${maxSteps}`);
  if(!pose)assert.equal(actual?.cost,expected?.cost);comparisons++;
 }
}
const selected=run(planNavigation({mode:'pose',start:{x:0,y:0,facingHex:0},candidates:[{index:0,rank:[2,'a']},{index:1,rank:[1,'b']},{index:2,rank:[1,'a']}]}),()=>({goal:true}));
assert.equal(selected.candidate,null);assert.equal(selected.nearest,2);
const reachable=run(planNavigation({mode:'pose',start:{x:0,y:0,facingHex:0},candidates:[{index:0,rank:[2]},{index:1,rank:[1],reachable:true}]}),()=>({goal:true}));assert.equal(reachable.candidate,1);
console.log(`PASS ${comparisons} exact legacy route comparisons: weighted hazards, water costs, facing, obstacles, budget limits, unreachable targets and candidate ties`);
