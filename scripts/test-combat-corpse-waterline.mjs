import fs from 'node:fs';import vm from 'node:vm';
import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {corpseGroundBlend,corpseGroundPoint,cacheCorpseWaterline,corpseWaterline,cacheStandingWaterline,standingWaterlineEligible,createCorpseWaterlineMask} from '../js/combat-corpse-waterline.mjs';
const root=new THREE.Group(),g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute([-1,0,0,1,0,0,0,2,1],3));root.add(new THREE.Mesh(g,new THREE.MeshBasicMaterial()));
const entity={alive:false,x:0,y:0,deathPresentationStartedAt:1},matrix=new THREE.Matrix4();let calls=0;
const sample=()=>{calls++;return {depth:0,water:1};};
assert.equal(cacheCorpseWaterline(root,entity,matrix,1,0,sample,1),true);
assert.deepEqual(corpseWaterline(entity).segments,[[-.5,0,.5,0]].map(a=>[a[2],a[3],a[0],a[1]]));
const before=calls;assert.equal(cacheCorpseWaterline(root,entity,matrix,1,0,sample,1),false);assert.equal(calls,before);
cacheCorpseWaterline(root,entity,matrix,1,0,()=>({depth:0,water:3}),2);assert.equal(corpseWaterline(entity).segments.length,0,'Submerged body has no boundary');
cacheCorpseWaterline(root,entity,matrix,1,0,()=>({depth:0,water:0}),3);assert.equal(corpseWaterline(entity).segments.length,0,'Dry body has no boundary');
console.log('PASS exact mesh waterline, cached sampling, changed water level, dry and fully submerged exclusion');

// Two separated legs must retain two physical intersections, not a unit ellipse.
const legs=new THREE.Group();
for(const x of [-.3,.3]){const leg=new THREE.Mesh(new THREE.BoxGeometry(.2,2,.2),new THREE.MeshBasicMaterial());leg.position.set(x,1,0);legs.add(leg);}
const standing={alive:true,x:0,y:0};
assert(standingWaterlineEligible(standing));
assert(cacheStandingWaterline(legs,standing,matrix,1,0,sample,1,'ready'));
const legRecord=corpseWaterline(standing);
assert(legRecord.segments.length>0);
assert(legRecord.segments.every(([ax,,bx])=>ax*bx>0),'No foam bridge across the gap between legs');
const standingCalls=calls;
assert.equal(cacheStandingWaterline(legs,standing,matrix,1,0,sample,1,'ready'),false);
assert.equal(calls,standingCalls,'Stationary geometry is cached');
assert(cacheStandingWaterline(legs,standing,matrix,1,0,sample,1,'new-ready'),'Changed pose invalidates intersection');

// Use posed skinned vertices, not the unposed source positions.
const skinGeometry=g.clone();
skinGeometry.setAttribute('skinIndex',new THREE.Uint16BufferAttribute(new Array(12).fill(0),4));
skinGeometry.setAttribute('skinWeight',new THREE.Float32BufferAttribute([1,0,0,0,1,0,0,0,1,0,0,0],4));
const skin=new THREE.SkinnedMesh(skinGeometry,new THREE.MeshBasicMaterial()),bone=new THREE.Bone();skin.add(bone);skin.bind(new THREE.Skeleton([bone]));bone.position.y=4;
const rig=new THREE.Group();rig.add(skin);const posed={alive:true};
cacheStandingWaterline(rig,posed,matrix,1,0,sample,1);
assert.equal(corpseWaterline(posed).segments.length,0,'Raised posed geometry is above the water');

let clears=0,strokes=0;
globalThis.document={createElement:()=>({getContext:()=>({fillRect(){clears++;},stroke(){strokes++;}})})};
globalThis.Path2D=class{moveTo(){}lineTo(){}};
const mask=createCorpseWaterlineMask();mask.update([{entity:standing}]);
const cachedClears=clears;mask.update([{entity:standing}]);assert.equal(clears,cachedClears);
standing.walkPresentation={seconds:0};
assert.equal(standingWaterlineEligible(standing),false);
mask.update([{entity:standing}]);
assert(clears>cachedClears,'Walking immediately removes the standing mask');
assert.equal(corpseWaterline(standing),undefined,'Discard walking record to avoid stale waterline on stopping');
assert.equal(cacheStandingWaterline(legs,standing,matrix,1,0,sample,1),false);
delete standing.walkPresentation;standing.x=2;
assert(cacheStandingWaterline(legs,standing,matrix,1,0,sample,1));mask.update([{entity:standing}]);
assert(strokes>0);
standing.fled=true;assert.equal(standingWaterlineEligible(standing),false);mask.update([{entity:standing}]);
mask.dispose();
console.log('PASS separated standing legs, skinned pose, cache reuse, walk exclusion, stopping and fled removal');

// Rain changes water height without changing the posed model.
let transformed=0;const mesh=root.children[0],originalVertex=mesh.getVertexPosition.bind(mesh);
mesh.getVertexPosition=(i,out)=>{transformed++;return originalVertex(i,out);};
const rainUnit={alive:true,x:0,y:0};
cacheStandingWaterline(root,rainUnit,matrix,1,0,()=>({depth:0,water:.5}),10,'idle');
const firstTransforms=transformed,oldSegments=JSON.stringify(corpseWaterline(rainUnit).segments);
cacheStandingWaterline(root,rainUnit,matrix,1,0,()=>({depth:0,water:1}),11,'idle');
assert.equal(transformed,firstTransforms,'Rain must reuse posed mesh vertices');
assert.notEqual(JSON.stringify(corpseWaterline(rainUnit).segments),oldSegments,'Fringing still follows changing water height');
cacheStandingWaterline(root,rainUnit,matrix,1,0,sample,12,'changed-pose');
assert(transformed>firstTransforms,'A changed pose must rebuild transformed vertices');
console.log('PASS rain reuses posed vertices while waterline and pose changes remain correct');

// A prone body can lie across the bank while its old standing anchor is dry.
const displaced=root.clone();displaced.position.x=8;
const bankCorpse={alive:false,x:0,y:0,deathPresentationStartedAt:20};
cacheCorpseWaterline(displaced,bankCorpse,matrix,1,0,sample,1);
assert.deepEqual(corpseGroundPoint(bankCorpse),{x:8,y:0});
const resting=corpseGroundPoint(bankCorpse);
displaced.rotation.z=.2;
cacheCorpseWaterline(displaced,bankCorpse,matrix,1,.5,sample,2);
assert.strictEqual(corpseGroundPoint(bankCorpse),resting,'Terrain tilt and changed water must not move the resting sample');
bankCorpse.deathPresentationStartedAt++;
assert.equal(corpseGroundPoint(bankCorpse),null,'A new death cannot reuse a previous resting sample');
bankCorpse.alive=true;assert.equal(corpseGroundPoint(bankCorpse),null);
console.log('PASS displaced corpse footprint, stable terrain sample, and death invalidation');

const service=fs.readFileSync('js/combat-lighting-services.js','utf8');
const waterContext=vm.createContext({worldPointForHex:(x,y)=>({x,y}),isIndoorWorldPoint:()=>false,combatShadowScale:()=>[1,10,1],adventurePartyDirectUnits:{corpseGroundPoint:()=>({x:8,y:0})},combatGpu:{streamSample:()=>({depth:0,water:0}),unitGroundSample:(x,y)=>({depth:x===8?.65:0,bedDepth:x===8?.65:0,water:x===8?.49:0})}});
vm.runInContext(service.slice(service.indexOf('function combatUnitStreamPresentation('),service.indexOf('function drawDirectCombatUnit(')),waterContext);
const wet=waterContext.combatUnitStreamPresentation({alive:false,x:0,y:0});
assert.equal(wet.water,.49);assert.equal(wet.drop,6.5,'A corpse anchored on dry ground settles using the wet resting footprint');
assert.equal(waterContext.combatUnitStreamPresentation({alive:true,x:0,y:0}).drop,0,'Standing units keep their original ground sample');
console.log('PASS production corpse depth/drop uses resting footprint; standing placement unchanged');

// End-of-fall and cached frames must agree when the footprint is shallower.
const fallen={alive:false,x:0,y:0};
waterContext.combatGpu.unitGroundSample=x=>({depth:x===0?.7:.1,bedDepth:x===0?.7:.1,water:x===0?.49:0});
waterContext.adventurePartyDirectUnits.corpseGroundPoint=()=>null;
const landing=waterContext.combatUnitStreamPresentation(fallen);
waterContext.adventurePartyDirectUnits.corpseGroundPoint=()=>({x:8,y:0});
const settledFrame=waterContext.combatUnitStreamPresentation(fallen);
assert.equal(settledFrame.drop,landing.drop,'Caching cannot lift a corpse out of the river');
assert.equal(settledFrame.depth,landing.depth,'Shader clipping retains landing depth');
assert.equal(settledFrame.wetShade,1,'Water must not darken dead models');
assert.equal(wet.wetShade,1,'Deeper resting samples must not darken dead models either');
console.log('PASS shallow-bank cache transition preserves landing depth and disables water darkening');

const eased={alive:false,x:0,y:0,deathPresentationStartedAt:300};
cacheCorpseWaterline(root,eased,matrix,1,0,sample,1);const initialRecord=corpseWaterline(eased),start=initialRecord.restedAt;
assert.equal(corpseGroundBlend(eased,start),0);assert.equal(corpseGroundBlend(eased,start+150),.5);assert.equal(corpseGroundBlend(eased,start+300),1);
const oldGeometry=initialRecord.geometry;
cacheCorpseWaterline(root,eased,matrix,1,.4,sample,1);
assert.strictEqual(corpseWaterline(eased).geometry,oldGeometry,'Depth easing reuses transformed corpse vertices');
assert.equal(corpseWaterline(eased).restedAt,start,'Waterline updates cannot restart easing');
waterContext.combatGpu.unitGroundSample=x=>({depth:x===8?.65:0,bedDepth:x===8?.65:0,water:x===8?.49:0});
let blend=0;waterContext.adventurePartyDirectUnits.corpseGroundBlend=()=>blend;
const drops=[];for(blend of [0,.25,.5,.75,1]){const p=waterContext.combatUnitStreamPresentation(fallen);drops.push(p.drop);assert.equal(p.settling,blend<1);}
assert.deepEqual(drops,[0,1.625,3.25,4.875,6.5]);
console.log('PASS finite landing ease, stable start time, shared depth and reused corpse vertices');

// Draw order is a view concern, not a change to the world-space waterline.
const maskA={alive:true},maskB={alive:true},dry={alive:true};
cacheStandingWaterline(root,maskA,matrix,1,0,sample,1);
cacheStandingWaterline(root,maskB,matrix,1,0,sample,1);
cacheStandingWaterline(root,dry,matrix,1,0,()=>({water:0,depth:0}),1);
const stableMask=createCorpseWaterlineMask();stableMask.update([{entity:maskA},{entity:maskB}]);
const uploads=stableMask.texture.version,draws=strokes;
stableMask.update([{entity:maskB},{entity:dry},{entity:maskA}]);
assert.equal(stableMask.texture.version,uploads,'Reordering units or adding dry geometry must not upload the mask');
assert.equal(strokes,draws,'Unchanged waterlines must not rasterize again');
stableMask.update([{entity:maskA}]);assert(stableMask.texture.version>uploads,'Removing a wet unit invalidates the mask');
stableMask.dispose();
const samplesBeforeEase=calls;
cacheStandingWaterline(root,maskA,matrix,1,.2,sample,1);
assert.equal(calls,samplesBeforeEase,'Depth-only settling reuses water samples');
const easedSegments=corpseWaterline(maskA).segments;
const reference={alive:true};cacheStandingWaterline(root,reference,matrix,1,.2,sample,1);
assert.deepEqual(easedSegments,corpseWaterline(reference).segments,'Reused samples match freshly sampled geometry');
console.log('PASS order-independent mask, dry-record exclusion, removal invalidation and depth-only sample reuse');
