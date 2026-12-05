import {SCENE_STYLE} from '../js/exploration-scene-style.mjs';
import fs from 'node:fs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createCombatTestMap} from '../js/combat-test-map.mjs';
import {terrainForEncounter} from '../js/exploration-encounters.mjs';
import {floorFragmentIndex} from '../js/combat-surface-lighting.mjs';
import {updateSurfaceBuffers} from '../js/combat-render-cache.mjs';
const map=createCombatTestMap('grass');
const terrain=terrainForEncounter(map,map.start,new Set(),64,31.5);
const fragments=floorFragmentIndex(terrain.spaces,64,31.5),faces=[];
for(let y=terrain.hexBounds.minY;y<=terrain.hexBounds.maxY;y++)for(let x=terrain.hexBounds.minX;x<=terrain.hexBounds.maxX;x++)for(const f of fragments({x,y}))faces.push({points:f.polygon,snowEligible:1});

const dir='native/godot/generated/outdoor';
const chunks=new Map();for(const face of faces){const p=face.points[0],key=Math.floor(p.x/512)+','+Math.floor(p.y/256);if(!chunks.has(key))chunks.set(key,[]);chunks.get(key).push(face);}
const sourceLift=SCENE_STYLE.tacticalWallPixels/SCENE_STYLE.wallMetres;
if(sourceLift!==10)throw Error('Browser snow projection changed: update the native conversion and fixture');
let maxError=0,vertices=0,triangles=0;
for(const [key,group] of chunks){
 const g=new THREE.BufferGeometry();updateSurfaceBuffers(g,group,THREE,()=>{},false,8,true);
 const name='snow-chunk-'+key.replace(',','_'),b=fs.readFileSync(dir+'/'+name+'.bin'),p=new Float32Array(b.buffer,b.byteOffset,b.length/4),ib=fs.readFileSync(dir+'/'+name+'-index.bin'),indices=new Int32Array(ib.buffer,ib.byteOffset,ib.length/4),source=g.attributes.position.array;
 if(source.length!==p.length||indices.length!==g.index.array.length)throw Error(name+' topology size differs');
 for(let i=0;i<indices.length;i++)if(indices[i]!==g.index.array[i])throw Error(name+' index differs at '+i);
 for(let i=0;i<p.length;i+=3)maxError=Math.max(maxError,Math.abs(p[i]-source[i]*1.5/64),Math.abs(p[i+2]-source[i+1]*Math.sqrt(3)*.75/31.5));
 vertices+=p.length/3;triangles+=indices.length/3;g.dispose();
}
if(maxError>0.000004)throw Error('Position mismatch '+maxError);
console.log(JSON.stringify({test:'SOURCE_SNOW_MESH_AUDIT_PASS',chunks:chunks.size,vertices,triangles,maxHorizontalError:maxError,subdivisions:8,sourcePixelsPerDepth:sourceLift}));
