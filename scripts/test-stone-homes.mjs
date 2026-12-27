import assert from 'node:assert/strict';
import {Scene} from '../assets/vendor/three/three.module.min.js';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {loadHomes,placeHomes} from '../js/house-mesh.mjs';
import {parsePack,seedPack} from '../js/exploration-authoring.mjs';
for(const walls of ['stone','timber'])for(const ridge of ['ns','ew']){
 for(const a of [1,2,3])for(const b of [1,2,3]){
  let m=timberHome(meadow('test','Test'),{x:2,z:2},{x:4,z:5},'s',ridge,'slate',a,'stone');
  m=timberHome(m,{x:5,z:2},{x:7,z:5},'s',ridge,'teal',b,walls);
  const groups=await loadHomes(parsePack(JSON.stringify(seedPack(m))).maps[0]);
  const g=groups.find(g=>g.homes[0].x===2);
  assert.equal(g.homes[0].walls,'stone');
  const first=g.masonry.filter(b=>b.palette==='slate');
  assert.equal(first.length,14*(a-1)-4*(Math.min(a,b)-1));
  assert(first.every(b=>b.plan.parts.some(p=>p[0]===0)&&!b.plan.parts.some(p=>p[7]===7)));
  if(a>b){
   const shared=first.filter(panel=>panel.rotation===Math.PI/2);
   const roofLine=g.upper[0].levels[b-1];
   const besideRoof=shared.filter(panel=>panel.bottom===roofLine);
   assert.equal(besideRoof.length,4);
   assert(besideRoof.every(panel=>panel.request.kind==='wall'&&!panel.plan.parts.some(p=>p[0]===5)),'window embedded in adjacent roof');
   if(a>b+1)assert(shared.some(panel=>panel.bottom>roofLine&&panel.request.kind==='window'),'windows above the roof should remain');
  }
  assert.equal(placeHomes(new Scene(),groups,3,3.5),2);
  assert.equal(placeHomes(new Scene(),groups,3,3.5,true),0);
 }
}
console.log('PASS 36 stone and mixed rows, save, party walls and cutaway');
