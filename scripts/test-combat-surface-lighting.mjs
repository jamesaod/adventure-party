import {extractCombatFunction} from './combat-test-source.mjs';
import assert from 'node:assert/strict';
import {clipPolygon,polygonArea,hexPolygon,worldHex,floorFragmentIndex,faceLightFragments,orderSurfaceActors} from '../js/combat-surface-lighting.mjs';
import {solidPrism} from '../js/exploration-combat-geometry.mjs';
import {spellEffectLightSources,spellSurfaceRadiance} from '../js/spell-illumination.mjs';
const rect=(left,top,right,bottom)=>[{x:left,y:top},{x:right,y:top},{x:right,y:bottom},{x:left,y:bottom}];
// A wall crosses the tactical hex; the floor can exist on both sides, or only
// in a sliver whose center is inside a solid block. Neither side may disappear.
const whole=hexPolygon(0,0),index=floorFragmentIndex([{polygon:rect(-40,-30,0,30)},{polygon:rect(0,-30,40,30)}]);
const halves=index({x:0,y:0});assert.equal(halves.length,2);assert(halves[0].point.x<0&&halves[1].point.x>0);
assert(Math.abs(halves.reduce((a,f)=>a+Math.abs(polygonArea(f.polygon)),0)-Math.abs(polygonArea(whole)))<1e-7);
assert.equal(index({x:0,y:0}),halves,'Static fragments are reused');
const sliver=floorFragmentIndex([{polygon:rect(20,-30,40,30)}])({x:0,y:0});assert.equal(sliver.length,1);assert(sliver[0].point.x>0);
assert.equal(clipPolygon(whole,rect(100,100,110,110)).length,0);assert.equal(Math.abs(polygonArea(clipPolygon(whole,[...rect(-40,-30,40,30)].reverse()))),Math.abs(polygonArea(whole)));
for(const angle of [0,Math.PI/3,2*Math.PI/3,Math.PI,4*Math.PI/3,5*Math.PI/3]){
 const a={x:-96,y:-5},b={x:96,y:5},face=solidPrism(a,b,3,35).faces[0],parts=faceLightFragments(face);
 assert(parts.length>=4);assert(parts.every(p=>p.points.length===4));
 const lengths=parts.map(p=>Math.hypot(p.points[1].x-p.points[0].x,p.points[1].y-p.points[0].y));assert(Math.abs(lengths.reduce((x,y)=>x+y,0)-Math.hypot(b.x-a.x,b.y-a.y))<1e-6,'Wall light pieces cover the face exactly once');
 const project=p=>({x:p.x*Math.cos(angle)-p.y/.568*Math.sin(angle),y:p.x*Math.sin(angle)*.568+p.y*Math.cos(angle)});
 const wa={x:-100,y:0},wb={x:100,y:0},pa=project(wa),pb=project(wb),forward={x:Math.sin(angle)*10/.568,y:Math.cos(angle)*10};
 const front={x:forward.x,y:forward.y},back={x:-forward.x,y:-forward.y};
 const wall={wall:{a:wa,b:wb},sortY:Math.max(pa.y,pb.y),sortX:0,id:'wall'},u={entity:front,sortY:project(front).y,sortX:0,id:'front'},v={entity:back,sortY:project(back).y,sortX:0,id:'back'};
 const sorted=orderSurfaceActors([u,wall,v],project,p=>p).map(x=>x.id);
 assert(sorted.indexOf('wall')<sorted.indexOf('front'),'Back wall cannot cut off the unit');assert(sorted.indexOf('back')<sorted.indexOf('wall'),'Foreground wall still conceals units behind it');
}
const edgeFace={cap:false,points:[{x:32,y:-42,elevation:0},{x:32,y:42,elevation:0},{x:32,y:42,elevation:35},{x:32,y:-42,elevation:35}]};
assert(Math.abs(faceLightFragments(edgeFace).reduce((sum,f)=>sum+Math.hypot(f.points[1].x-f.points[0].x,f.points[1].y-f.points[0].y),0)-84)<1e-7,'Shared hex edges receive light once');
const units={caster:{x:1,y:2},target:{x:4,y:2}},lookup=id=>units[id];
const explosion={x:3,y:4,radiusHexes:2,started:100,duration:800};
let lights=spellEffectLightSources({fireballExplosionFx:explosion},500,lookup);assert.equal(lights.length,1);assert.equal(lights[0].x,3);assert(lights[0].intensity>2);assert.equal(spellEffectLightSources({fireballExplosionFx:explosion},901,lookup).length,0);
const projectileFx={kind:'fireball',lightPath:{from:units.caster,to:units.target},t:.5};lights=spellEffectLightSources({projectileFx},500,lookup);assert.equal(lights[0].x,2.5);assert.equal(lights[0].y,2);assert.equal(spellEffectLightSources({projectileFx:{...projectileFx,kind:'arrow'}},500,lookup).length,0);
for(const kind of ['fireball','flame-arrow','acid-arrow','magic-missile'])assert(spellEffectLightSources({projectileFx:{...projectileFx,kind}},500,lookup).length);
const fx={started:100,duration:800,unitId:'target'};
for(const key of ['castingGlowFx','fireDamageFx','magicEffectFx'])assert(spellEffectLightSources({[key]:[fx]},500,lookup).length);
for(const key of ['dragonBreathFx','colorSprayFx'])assert(spellEffectLightSources({[key]:{...fx,cells:[units.target]}},500,lookup).length);
assert(spellEffectLightSources({lightningFx:{...fx,points:[units.caster,units.target]}},500,lookup).length);
assert(spellEffectLightSources({shockingGraspFx:{...fx,casterId:'caster',targetId:'target'}},500,lookup).length);
const sphere={id:'sphere',type:'flaming-sphere',cells:[{x:1,y:1}]};lights=spellEffectLightSources({areaEffects:[sphere]},500,lookup);sphere.cells=[{x:9,y:2}];assert.equal(spellEffectLightSources({areaEffects:[sphere]},600,lookup)[0].x,9);assert.equal(spellEffectLightSources({},600,lookup).length,0);
assert(spellSurfaceRadiance({x:1,y:1},lights,()=>1)[0]>0);assert.deepEqual(spellSurfaceRadiance({x:1,y:1},lights,()=>0),[0,0,0]);
console.log('PASS split-hex floor coverage/slivers/cache, wall hex segmentation, six-angle unit/wall depth, luminous spell families, world projectile paths, mobile sphere and expired flashes');

const {combatTorchLightPlacement,COMBAT_TORCH_LIGHT_WALL_DISTANCE_METRES}=await import('../js/combat-torch-light.mjs');
const {SCENE_STYLE,torchPlacement}=await import('../js/exploration-scene-style.mjs');
const {blankEdgeMap}=await import('../js/exploration-authoring.mjs');
const {paintEdge}=await import('../js/exploration-edges.mjs');
assert.equal(COMBAT_TORCH_LIGHT_WALL_DISTANCE_METRES,.3048);
const cellW=128,cellH=128*.568,terrain={cellW,cellH,project:(x,z)=>({x:(x-3)*cellW,y:(z-7)*cellH})};
for(const [axis,x,z] of [['h',4,4],['v',5,4],['h',4,5],['v',4,4]]){
 const map=blankEdgeMap('torch-clearance','Torch clearance');paintEdge(map,{axis,x,z},'wall');const placement=torchPlacement(map,{x:4,z:4}),before={...placement};
 for(const depth of [3,6]){
  const light=combatTorchLightPlacement(placement,terrain,SCENE_STYLE,depth),plane=terrain.project(placement.wallX/3,placement.wallZ/3);
  const metres=Math.hypot(light.world.x-plane.x,(light.world.y-plane.y)/(cellH/cellW))/cellW*3-depth/2/cellW*3;
  assert(Math.abs(metres-.3048)<1e-10,'Exactly 12 inches from the rendered face, on all four mounts');
  assert.deepEqual(placement,before,'Exploration flame and sconce artwork stay unchanged');
  assert(Math.abs((light.hex.x+light.hex.y/2)*64-light.world.x)<1e-9);assert(Math.abs(light.hex.y*31.5-light.world.y)<1e-9,'No hex-center snapping');
  assert(Math.abs(terrain.project(light.point.x/3,light.point.z/3).x-light.world.x)<1e-9);assert(Math.abs(terrain.project(light.point.x/3,light.point.z/3).y-light.world.y)<1e-9,'Physical exposure and supplemental light share one position');
 }
}
const standing={x:6,z:9,y:2.35,attached:false};const unchanged=combatTorchLightPlacement(standing,terrain,SCENE_STYLE);assert.deepEqual(unchanged.point,standing.attached?{}:{x:6,z:9,y:2.35});
console.log('PASS four-sided combat torch clearance, variable wall thickness, shared unsnapped source and unchanged exploration/freestanding placement');

const {wallLightBandRuns}=await import('../js/wall-light-bands.mjs');
const bandFace={points:[{x:0,y:0},{x:120,y:60}]},at=t=>({x:120*t,y:60*t});
for(const width of [1,7,64,97,256,2048]){
 const parts=[0,.13,.5,.71,1].slice(1).map((hi,i)=>({points:[at([0,.13,.5,.71][i]),at(hi)]})),coverage=Array(width).fill(0);
 for(const run of wallLightBandRuns(bandFace,parts,width))for(let x=run.start;x<run.end;x++)coverage[x]++;
 assert(coverage.every(n=>n===1),'Every strip texel has exactly one owner: no gap, overlap or repeated opacity at a lighting join');
}
console.log('PASS seam-free wall light-band coverage at six render resolutions');

const {spriteSurfaceBrightness}=await import('../js/sprite-surface-lighting.mjs');
const full={multiply:[255,255,255],boost:[0,0,0]},dim={multiply:[128,128,128],boost:[0,0,0]};
assert.equal(spriteSurfaceBrightness(full,1),1);assert(Math.abs(spriteSurfaceBrightness(dim,1)-128/255)<1e-10);
assert(Math.abs(spriteSurfaceBrightness(dim,.2)-128/255*.2)<1e-10,'Sprite combines material exposure with the hex distance fade');
assert(spriteSurfaceBrightness(dim,.2,[.3,.3,.3])>spriteSurfaceBrightness(dim,.2),'Spell light offsets sprite darkness');
assert.equal(spriteSurfaceBrightness({multiply:[255,255,255],boost:[250,250,250]},1),1,'Bright torches never overexpose pre-rendered art');
console.log('PASS sprite surface brightness matches exposure/distance, responds to spell light and preserves bright artwork');

const {readCombatFixture:readFileSync}=await import('./combat-test-source.mjs'),vm=await import('node:vm');
const engine=readFileSync(new URL('../js/adventure-party.js?v=natural-ac1',import.meta.url),'utf8'),drawStart=engine.indexOf('function drawSpriteFacing('),drawEnd=engine.indexOf('\nfunction clearCombatMessage(',drawStart),draws=[],stack=[];
const context={filter:'none',globalAlpha:1,save(){stack.push({filter:this.filter,globalAlpha:this.globalAlpha});},restore(){Object.assign(this,stack.pop());},translate(){},scale(){},drawImage(image){draws.push({image,filter:this.filter,alpha:this.globalAlpha});}};
const sprite={complete:true,naturalWidth:40,naturalHeight:50},unit={x:2,y:3};
const sandbox = {drawFlamingSword:()=>{},ctx:context,unitPoseDefinition:()=>null,activeUnitPoseName:()=> 'stand',enlargeVisualScale:()=>1,combatSpriteBrightness:()=>.35,getUnitEffect:(u,id)=>id==='mirror-image'?{data:{images:1}}:null,visualMirrorOffsets:()=>[{x:3,y:0}],activeEnlargeTransitionFx:()=>null,activeCastingGlowFx:()=>({}),drawCastingGlowSilhouette:()=>assert.equal(context.filter,'none','Casting glow stays emissive'),adventurePartySun:{drawingGround:false,draw(){assert.equal(context.filter,'none','Ground shadow is not sprite-filtered');}},console};
// Exercise the real adapter; isolate only cached outline artwork generation.
sandbox.outlinedMapUnitSprite=(source,width,height)=>({image:source,pad:1,width:width+2,height:height+2});
vm.createContext(sandbox);vm.runInContext(extractCombatFunction(engine,'drawOutlinedMapUnitSprite'),sandbox);vm.runInContext(extractCombatFunction(engine,'drawSpriteFacing'),sandbox);sandbox.drawSpriteFacing(sprite,{x:0,y:0},40,50,'right','right',unit);
assert.equal(draws.length,2);assert(draws.every(d=>d.image===sprite&&d.filter==='brightness(0.35)'),'Main sprite and mirror copies use brightness without altering the source');assert.equal(context.filter,'none','Later HP bars/UI retain their original brightness');assert.equal(stack.length,0);
sandbox.adventurePartySun.drawingGround=true;sandbox.drawSpriteFacing(sprite,{x:0,y:0},40,50,'right','right',unit);assert.equal(draws.length,2);
console.log('PASS production sprite-only filter, mirror copies, unfiltered casting glow/ground shadow, source preservation and restored UI context');
