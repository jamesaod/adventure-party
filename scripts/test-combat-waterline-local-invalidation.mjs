import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {cacheStandingWaterline,corpseWaterline} from '../js/combat-corpse-waterline.mjs';
const root=new THREE.Group();root.add(new THREE.Mesh(new THREE.BoxGeometry(2,2,2),new THREE.MeshBasicMaterial()));
const matrix=new THREE.Matrix4();let calls=0,level=0,terrain=1;
function run(mode){
 const unit={alive:true,x:0,y:0},reference={alive:true,x:0,y:0};
 const sample=(x)=>{calls++;if(mode==='stream'||mode==='mixed'&&x<0)return {depth:.2,water:.1,basinDepth:null};const depth=mode==='dry'?.01:.14;return {depth,water:Math.max(0,level-.1524+depth),basinDepth:depth};};
 level=0;cacheStandingWaterline(root,unit,matrix,1,0,sample,{terrain,level});const initial=calls,record=corpseWaterline(unit);
 for(level of [.005,.01]){const changed=cacheStandingWaterline(root,unit,matrix,1,0,sample,{terrain,level});assert.equal(changed,false);assert.strictEqual(corpseWaterline(unit),record,'Unchanged surface retains mask record identity');}
 assert.equal(calls,initial,'Dry and stream-only footprints do not query terrain again');
 for(level of [.03,.08,.15,.06,0]){
  const before=calls;cacheStandingWaterline(root,unit,matrix,1,0,sample,{terrain,level});assert.equal(calls,before,'Rising and falling levels reuse terrain samples');
  cacheStandingWaterline(root,reference,matrix,1,0,sample,`${mode}:${level}`);
  assert.deepEqual(corpseWaterline(unit).segments,corpseWaterline(reference).segments,'Cached intersection equals full resampling: '+mode+' '+level);
 }
 const before=calls;terrain++;cacheStandingWaterline(root,unit,matrix,1,0,sample,{terrain,level});assert(calls>before,'Terrain edits resample');
 let n=calls;cacheStandingWaterline(root,unit,matrix,1,0,sample,{terrain,level},'new-pose');assert(calls>n,'Pose changes resample');
 n=calls;unit.x++;cacheStandingWaterline(root,unit,matrix,1,0,sample,{terrain,level},'new-pose');assert(calls>n,'Movement resamples');
}
for(const mode of ['stream','dry','basin','mixed'])run(mode);
const unknown={alive:true};let unknownCalls=0;
const generic=()=>{unknownCalls++;return {depth:0,water:level};};
level=.1;cacheStandingWaterline(root,unknown,matrix,1,0,generic,{terrain:1,level});const before=unknownCalls;
level=.2;cacheStandingWaterline(root,unknown,matrix,1,0,generic,{terrain:1,level});assert(unknownCalls>before,'Unclassified samplers keep safe full resampling');
console.log('PASS local waterline invalidation: stream/dry/mixed regions, exact rising/falling intersections, terrain/pose/movement changes and generic fallback');
// Vertical corpse settling must still intersect the same cached local water.
const {cacheCorpseWaterline}=await import('../js/combat-corpse-waterline.mjs');
const corpse={alive:false,x:0,y:0,deathPresentationStartedAt:5},corpseReference={...corpse};let corpseCalls=0;
const corpseSample=x=>{corpseCalls++;return x<0?{depth:.2,water:.1,basinDepth:null}:{depth:.14,water:Math.max(0,level-.1524+.14),basinDepth:.14};};
for(const [n,depth] of [0,.05,.1,.15].entries()){
 level=.04+n*.01;const before=corpseCalls;
 cacheCorpseWaterline(root,corpse,matrix,1,depth,corpseSample,{terrain:10,level});
 if(n)assert.equal(corpseCalls,before,'Settling corpse reuses terrain samples');
 cacheCorpseWaterline(root,corpseReference,matrix,1,depth,corpseSample,'corpse-'+n);
 assert.deepEqual(corpseWaterline(corpse).segments,corpseWaterline(corpseReference).segments);
}
console.log('PASS mixed-bank corpse settlement matches full resampling');
