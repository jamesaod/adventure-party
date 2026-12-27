import assert from 'node:assert/strict';
import {meadow} from '../js/timber-home.mjs';
import {fortify,parsePack,seedPack,eraseBlocks} from '../js/exploration-authoring.mjs';
import {createExplorationState,act} from '../js/exploration-core.mjs';
import {gateSites} from '../js/gatehouse.mjs';
for(const dx of [0,1]){
 const dz=1-dx,p={x:7,z:7},a={x:7-dx,z:7-dz},b={x:7+dx,z:7+dz};
 const base=fortify(meadow('town','Town'),a,b,'rampart');
 assert.throws(()=>fortify(base,a,a,'gate'));
 const pack=parsePack(JSON.stringify(seedPack(fortify(base,p,p,'gate'))));
 const m=pack.maps[0];
 assert.equal(gateSites(m).length,1);
 for(const sign of [-1,1]){
  const state=createExplorationState(m);
  Object.assign(state,{x:7+dz*sign,z:7+dx*sign,facing:(dx?0:3)^(sign<0?2:0)});
  const step=k=>act(m,state,k);
  assert.equal(step('forward').changed,false);
  assert.equal(step('door').open,true);
  assert(step('forward').moved);
  assert(step('forward').moved);
  step('left');step('left');
  assert.equal(step('door').open,false);
  assert.equal(step('forward').changed,false);
 }
 eraseBlocks(pack,m,b,b);
 assert.equal(gateSites(m).length,0);
}
console.log('PASS placement, roundtrip, both gate axes, both approaches, movement and erase');
import {terrainForEncounter} from '../js/exploration-encounters.mjs';
import {transferRules} from './godotjs-battlefield/transfer-rules.mjs';
import {gateTerrain} from '../js/gatehouse.mjs';
const {compile}=await import('data:text/javascript,'+encodeURIComponent(transferRules()));
for(const dx of [0,1])for(let i=-7;i<=7;i++){
 const dz=1-dx,p={x:7,z:7};
 const m=fortify(fortify(meadow('town','Town'),{x:7-3*dx,z:7-3*dz},{x:7+3*dx,z:7+3*dz},'rampart'),p,p,'gate');
 const t=terrainForEncounter(m,{x:2,z:7+i},new Set(),64,31.5,1);
 const field=compile(gateTerrain(t,gateSites(m)));
 const lane=field.cells.filter(([q,r])=>{
  const {x,z}=t.cellAt(q,r);
  return !field.blocked.includes(q+','+r)&&Math.abs(x-7)<=dz&&Math.abs(z-7)<=dx;
 });
 const front=([q,r])=>{const {x,z}=t.cellAt(q,r);return (x-7)*dz+(z-7)*dx};
 const reached=lane.filter(p=>front(p)<0);
 for(const u of reached)for(const v of lane){
  const a=u[0]-v[0],b=u[1]-v[1];
  if(Math.max(Math.abs(a),Math.abs(b),Math.abs(a+b))===1&&!reached.includes(v)&&!field.edges.includes(u+':'+v)&&!field.edges.includes(v+':'+u))reached.push(v);
 }
 assert(reached.some(p=>front(p)>0),'No combat crossing '+dx+' '+i);
}
console.log('PASS both axes across 30 combat offsets');
