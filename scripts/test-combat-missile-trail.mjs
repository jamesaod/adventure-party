import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {extractCombatFunction} from './combat-test-source.mjs';
const source=fs.readFileSync('js/combat-effect-animation.js','utf8'),ctx=vm.createContext({});
vm.runInContext(['missileArcAt','missileTrailPoints'].map(n=>extractCombatFunction(source,n)).join('\n'),ctx);
for(const delta of [{x:400,y:0},{x:-400,y:0},{x:0,y:400},{x:0,y:-400}])for(const offset of [16,4.5]){
 const fx={start:{x:120,y:200},end:{x:120+delta.x,y:200+delta.y},arcHeight:0};
 for(const t of [0,.01,.05,.1,.25,.5,1]){
  const p=ctx.missileTrailPoints(fx,t,offset),available=400*t-offset;
  if(available<=0){assert.equal(p.length,0);continue;}
  const length=p.slice(1).reduce((n,v,i)=>n+Math.hypot(v.x-p[i].x,v.y-p[i].y),0);
  assert(Math.abs(length-Math.min(96,available))<1e-8);
  for(const v of p){const progress=((v.x-120)*delta.x+(v.y-200)*delta.y)/160000;assert(progress>=-1e-10&&progress<=t);}
 }
}
for(const ballistic of [false,true]){
 const fx={start:{x:0,y:0},end:{x:400,y:100},arcHeight:80,ballistic};
 const early=ctx.missileTrailPoints(fx,.1,16),far=early.at(-1);
 assert(Math.hypot(far.x,far.y)<1e-8,'Growing curved trail ends at release');
 for(const p of early){const u=p.x/400;assert(u>=-1e-10&&u<=.1+1e-10);assert(Math.abs(p.y-(100*u-ctx.missileArcAt(fx,u)))<.02);}
 const moved=ctx.missileTrailPoints({...fx,start:{x:50,y:-70},end:{x:450,y:30}},.1,16);
 early.forEach((p,i)=>{assert(Math.abs(moved[i].x-p.x-50)<1e-8);assert(Math.abs(moved[i].y-p.y+70)<1e-8);});
}
console.log('PASS missile trail starts empty, grows from release, caps at full length, follows arcs and remains aligned during camera pans');
