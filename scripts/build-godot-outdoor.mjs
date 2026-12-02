import fs from 'node:fs';
import {createStreamShoreDistance} from '../js/stream-shore-distance.mjs';
import {createStreamField,COMBAT_STREAM_PATH,streamBankWear} from '../js/combat-stream-field.mjs';
const {createCombatTestMap}=await import('../js/combat-test-map.mjs');
const sourceMap=createCombatTestMap('grass');
const {terrainForEncounter}=await import('../js/exploration-encounters.mjs');
const terrain=terrainForEncounter(sourceMap,sourceMap.start,new Set(),64,31.5);
const cells=[];const hb=terrain.hexBounds;
for(let y=hb.minY;y<=hb.maxY;y++)for(let x=hb.minX;x<=hb.maxX;x++)if(terrain.walkableHex(x,y))cells.push([x,y]);
const points=terrain.spaces.flatMap(s=>s.polygon).map(p=>({x:p.x*1.5/64,y:p.y*(Math.sqrt(3)*.75)/31.5}));
const renderBounds={left:Math.min(...points.map(p=>p.x)),right:Math.max(...points.map(p=>p.x)),top:Math.min(...points.map(p=>p.y)),bottom:Math.max(...points.map(p=>p.y))};
const settings=sourceMap.streamSettings;
const wearContext=vm.createContext({T:THREE,coverField,basinDepth,BASIN_MAX_METRES,WEAR_SETTINGS:{patchCoverage:.25,patchSize:3.4,patchSoftness:.4,patchWear:1,soilRelief:-1.8}});
vm.runInContext(extractCombatFunction(fs.readFileSync('js/combat-ground-wear.mjs','utf8').replaceAll('export function','function'),'createGroundWear'),wearContext);
const wear=wearContext.createGroundWear({loadTexture:()=>new THREE.Texture()});
const stream=createStreamField({size:1024,fit:true,groundDepth:(x,y)=>-wear.elevation(x,y,1,1)});stream.configure(COMBAT_STREAM_PATH,settings);
fs.mkdirSync('native/godot/generated/outdoor',{recursive:true});
fs.writeFileSync('native/godot/generated/outdoor/stream.bin',Buffer.from(stream.data.buffer));
const shore=createStreamShoreDistance();shore.configure(stream);
fs.writeFileSync('native/godot/generated/outdoor/shore.bin',Buffer.from(shore.data.buffer));
fs.writeFileSync('native/godot/generated/outdoor/map.json',JSON.stringify({id:'outdoor-field',radius:60,cells,domain:Object.fromEntries(cells.map(p=>[p.join(','),true])),hex_bounds:hb,render_bounds:renderBounds,tree_scale_per_hex:.18*240/210/64,blocked:[],edges:[],depths:{},settings,size:stream.size,bounds:stream.bounds,path:COMBAT_STREAM_PATH,probes:Array.from({length:81},(_,i)=>{const x=-20+i*.5,z=0,s=stream.sample(x,z);return {x,z,...s,ground:-s.depth*streamBankWear(s.depth,s.water)};})}));
for(const name of ['grass-short-v1.png','dirt-path-v1.png'])fs.copyFileSync('assets/textures/exploration/'+name,'native/godot/generated/outdoor/'+name);
console.log('OUTDOOR_EXPORT_PASS: original stream field and ground textures');
import vm from 'node:vm';
import path from 'node:path';
import {extractCombatFunction} from './combat-test-source.mjs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {coverHash,coverField,coverPlacements} from '../js/combat-cover-placement.mjs';
import {basinDepth,BASIN_MAX_METRES} from '../js/combat-wet-basins.mjs';
import {indexCoverGeometry} from '../js/cover-geometry.mjs';
import {CANOPY_GRASS_DEFAULTS} from '../js/grass-presets.mjs';
const ctx=vm.createContext({THREE,coverHash,indexCoverGeometry});vm.runInContext(extractCombatFunction(fs.readFileSync('js/combat-ground-cover.mjs','utf8'),'templates'),ctx);
const grass=ctx.templates(3,false,CANOPY_GRASS_DEFAULTS);
fs.writeFileSync('native/godot/generated/outdoor/grass.json',JSON.stringify({position:Array.from(grass.attributes.position.array),normal:Array.from(grass.attributes.normal.array),uv:Array.from(grass.attributes.uv.array),index:Array.from(grass.index.array)}));
const summerTrees=[['oak','assets/terrain/white-oak/oak-raised-green.gltf'],['maple','assets/terrain/sugar-maple/maple-green-balanced.gltf'],['maple-tall','assets/terrain/sugar-maple/variants/tall/maple-green-balanced.gltf'],['maple-broad','assets/terrain/sugar-maple/variants/broad/maple-green-balanced.gltf'],['beech','assets/terrain/american-beech/beech-green-balanced.gltf'],['birch','assets/terrain/sweet-birch/birch-green-balanced.gltf']];
const {BROADLEAF_FAMILIES}=await import('../js/broadleaf-family.mjs');
const familyIds=['white-oak','sugar-maple','sugar-maple-tall','sugar-maple-broad','american-beech','sweet-birch'];
const trees=summerTrees.flatMap(([id],i)=>BROADLEAF_FAMILIES[familyIds[i]].models.slice(0,3).map((model,season)=>[id+(season?'/'+['summer','fall','winter'][season]:''),'assets/terrain/'+BROADLEAF_FAMILIES[familyIds[i]].directory+'/'+model+'.gltf']));
for(const [id,file] of trees){const target='native/godot/generated/outdoor/'+id;fs.mkdirSync(target,{recursive:true});const gltf=JSON.parse(fs.readFileSync(file));for(const record of [...gltf.buffers,...(gltf.images||[])]){if(!record.uri||record.uri.startsWith('data:'))continue;const src=path.resolve(path.dirname(file),decodeURIComponent(record.uri.split('?' )[0]));const name=path.basename(src);fs.copyFileSync(src,path.join(target,name));record.uri=name;}// Bake the browser canopyExposure attribute into generated vertex color only.
const sourceBuffers=gltf.buffers.map(b=>fs.readFileSync(path.join(target,b.uri)));
const colors=[];let offset=0;const bufferIndex=gltf.buffers.length;
for(const mesh of gltf.meshes)for(const primitive of mesh.primitives){
 const material=gltf.materials[primitive.material];if(material.alphaMode!=='MASK')continue;
 const a=gltf.accessors[primitive.attributes.POSITION],v=gltf.bufferViews[a.bufferView];
 if(a.componentType!==5126||a.type!=='VEC3'||a.sparse)throw Error('Unsupported tree position accessor');
 const data=sourceBuffers[v.buffer],start=(v.byteOffset||0)+(a.byteOffset||0),stride=v.byteStride||12;
 const points=Array.from({length:a.count},(_,i)=>[0,1,2].map(c=>data.readFloatLE(start+i*stride+c*4)));
 let lo=Infinity,hi=-Infinity;for(const p of points){lo=Math.min(lo,p[1]);hi=Math.max(hi,p[1]);}
 const band=p=>Math.min(15,Math.max(0,Math.floor((p[1]-lo)/Math.max(.00001,hi-lo)*16)));
 const radii=Array(16).fill(0);for(const p of points)radii[band(p)]=Math.max(radii[band(p)],Math.hypot(p[0],p[2]));
 const color=new Float32Array(a.count*4);points.forEach((p,i)=>{let t=Math.max(0,Math.min(1,(Math.hypot(p[0],p[2])/Math.max(1,radii[band(p)])-.15)/.75));const exposure=t*t*(3-2*t);color.set([exposure,exposure,exposure,1],i*4);});
 const viewIndex=gltf.bufferViews.length;gltf.bufferViews.push({buffer:bufferIndex,byteOffset:offset,byteLength:color.byteLength,target:34962});
 primitive.attributes.COLOR_0=gltf.accessors.length;gltf.accessors.push({bufferView:viewIndex,componentType:5126,count:a.count,type:'VEC4'});
 colors.push(Buffer.from(color.buffer));offset+=color.byteLength;
}
if(offset)gltf.buffers.push({uri:'canopy-exposure.bin',byteLength:offset});fs.writeFileSync(path.join(target,'canopy-exposure.bin'),Buffer.concat(colors));
fs.writeFileSync(target+'/tree.gltf',JSON.stringify(gltf));}
console.log('VEGETATION_EXPORT_PASS: production canopy grass geometry; six production broadleaf variants with original textures');
// Explicit 3D texture imports: dynamic shader loads cannot rely on editor auto-detection.
function mipmaps(dir){for(const item of fs.readdirSync(dir,{withFileTypes:true})){const file=path.join(dir,item.name);if(item.isDirectory()){mipmaps(file);continue;}if(!/\.(png|jpg)$/i.test(file))continue;const sidecar=file+'.import';let text=fs.existsSync(sidecar)?fs.readFileSync(sidecar,'utf8'):'[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\nmipmaps/generate=false\n';text=text.replace('mipmaps/generate=false','mipmaps/generate=true');fs.writeFileSync(sidecar,text);}}
mipmaps('native/godot/generated/outdoor');

// Execute the original wear bake without its browser render host.
fs.writeFileSync('native/godot/generated/outdoor/wear.bin',Buffer.from(wear.mask.image.data));
const elevation=(x,z)=>{const c=stream.sample(x,z),blend=streamBankWear(c.depth,c.water);return wear.elevation(x,z,1,1)*(1-blend)-c.depth*blend;};
const placements=coverPlacements({grass:true,snowEligible:1,grassUnit:1,grassSquash:1,points:[{x:renderBounds.left,y:renderBounds.top},{x:renderBounds.right,y:renderBounds.top},{x:renderBounds.right,y:renderBounds.bottom},{x:renderBounds.left,y:renderBounds.bottom}]},{...CANOPY_GRASS_DEFAULTS,groundWater:(x,z)=>stream.sample(x,z).water,groundElevation:elevation,grassCoverage:(x,z)=>{const c=stream.sample(x,z);return Math.min(wear.coverage(x,z,1,1),1-streamBankWear(c.depth,c.water));}}).filter(p=>p.type===3);
const packed=new Float32Array(placements.length*5);placements.forEach((p,i)=>packed.set([p.x,p.groundElevation,p.y,p.seed,p.field],i*5));
fs.writeFileSync('native/godot/generated/outdoor/grass-instances.bin',Buffer.from(packed.buffer));
const mapFile='native/godot/generated/outdoor/map.json',metadata=JSON.parse(fs.readFileSync(mapFile));metadata.grass_count=placements.length;metadata.probes.forEach(p=>p.ground=elevation(p.x,p.z));fs.writeFileSync(mapFile,JSON.stringify(metadata));
console.log('GROUND_PLACEMENT_EXPORT_PASS: production wear/depressions and '+placements.length+' source canopy roots');

console.log("HEX_DOMAIN_EXPORT_PASS:",JSON.stringify({hexBounds:hb,playableHexes:cells.length,treeScalePerHex:.18*240/210/64}));
// Fixed comparison snapshot: execute the browser's actual forest initializer.
import {readCombatFixture} from './combat-test-source.mjs';
const browserSource=readCombatFixture('js/adventure-party.js','utf8');
const referenceUnits=[{id:'f0',x:-8,y:0},{id:'f1',x:-8,y:-1},{id:'h0',x:2,y:0},{id:'h1',x:2,y:-1}];
let randomState=8276;const seededMath=Object.create(Math);seededMath.random=()=>{randomState=(Math.imul(randomState,1664525)+1013904223)>>>0;return randomState/4294967296;};
const tileSet={id:'grass-outdoors',treeSheetSrc:'reference',treeCoverageRatio:1/20,treeClusterChance:.5,treeClusterMin:2,treeClusterMax:3,treeVariantCount:5,treeDrawHeight:240,treeSourceTileWidth:384,treeSourceTileHeight:512};
const context=vm.createContext({Math:seededMath,game:{session:{source:'combat-test'},condition:'grass'},combatSceneTerrain:terrain,explorationTerrain:null,combatFirTrees:{loadedFamilyIds:['white-oak','sugar-maple','sugar-maple-tall','sugar-maple-broad','american-beech','sweet-birch']},MAP_MIN_X:hb.minX,MAP_MAX_X:hb.maxX,MAP_MIN_Y:hb.minY,MAP_MAX_Y:hb.maxY,HEX_DIRS:[{x:1,y:0},{x:1,y:-1},{x:0,y:-1},{x:-1,y:0},{x:-1,y:1},{x:0,y:1}],treeDecorationCache:null,canvas:{style:{}},document:{getElementById:()=>null},allUnits:()=>referenceUnits,occupiedHexes:u=>[u],key:(x,y)=>`${x},${y}`,inside:(x,y)=>x>=hb.minX&&x<=hb.maxX&&y>=hb.minY&&y<=hb.maxY,hexDistance:(a,b)=>Math.max(Math.abs(a.x-b.x),Math.abs(a.y-b.y),Math.abs(a.x+a.y-b.x-b.y)),worldPointForHex:(x,y)=>({x:64*(x+y*.5),y:31.5*y}),combatGpu:{streamSample:(x,y)=>stream.sample(x*1.5/64,y*Math.sqrt(3)*.75/31.5)},activeCombatTerrainTileSet:()=>tileSet,TERRAIN_TREE_IMAGES:new Map([['grass-outdoors',true]]),visibleHexes:()=>cells.map(([x,y])=>({x,y})),isIndoorWorldPoint:()=>false,livingUnitAt:()=>null,adventurePartyTreeEnvironment:{treeExclusionProfile:()=>({radius:0}),treeExcludesTree:()=>false}});
for(const name of ['terrainHash','terrainRand','terrainTreeSeedChance','treeVariantCount','terrainTreeSeedDefinition','terrainTreeClusterPositions','visibleTreeDecorations','initializeFirMovementObstacles','treeYawDegrees'])vm.runInContext(extractCombatFunction(browserSource,name),context);
context.initializeFirMovementObstacles();
const catalog={5:'oak',11:'maple',17:'maple-tall',23:'maple-broad',29:'beech',35:'birch'};
const reference=JSON.parse(fs.readFileSync(mapFile));reference.reference_units=referenceUnits;
reference.source_trees=context.game.testTrees.map(t=>({cell:[t.x,t.y],x:(t.x+t.y*.5)*1.5,z:t.y*Math.sqrt(3)*.75,species:catalog[t.tileIndex],yaw:context.treeYawDegrees(t)*Math.PI/180}));
if(reference.source_trees.length!==40||reference.source_trees.some(t=>!t.species))throw Error('Unexpected browser forest snapshot');
fs.writeFileSync(mapFile,JSON.stringify(reference));
console.log('BROWSER_FOREST_SNAPSHOT_PASS: 40 source-initializer tree positions, specimens and yaw angles; seed 8276');
