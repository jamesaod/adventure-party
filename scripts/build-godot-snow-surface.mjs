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
const info=JSON.parse(fs.readFileSync(dir+'/map.json')),sb=fs.readFileSync(dir+'/stream.bin'),stream=new Float32Array(sb.buffer,sb.byteOffset,sb.length/4),wear=fs.readFileSync(dir+'/wear.bin');
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v)),smooth=(v,hi)=>{const t=clamp(v/hi,0,1);return t*t*(3-2*t);};
function sample(data,n,x,z,c,div=1){const ix=Math.floor(x),iz=Math.floor(z),u=x-ix,v=z-iz;const at=(a,b)=>data[(clamp(b,0,n-1)*n+clamp(a,0,n-1))*4+c]/div;return (at(ix,iz)*(1-u)+at(ix+1,iz)*u)*(1-v)+(at(ix,iz+1)*(1-u)+at(ix+1,iz+1)*u)*v;}
function height(x,z){const b=info.bounds;let d=0,w=0;if(x>=b[0]&&z>=b[1]&&x<=b[0]+b[2]&&z<=b[1]+b[3]){const fx=(x-b[0])/b[2]*info.size-.5,fz=(z-b[1])/b[3]*info.size-.5;d=sample(stream,info.size,fx,fz,0);w=sample(stream,info.size,fx,fz,1);}const blend=Math.max(smooth(d,.14),smooth(w,.02));return (-.1524*sample(wear,1024,(x+64)*8-.5,(z+64)*8-.5,1,255)*(1-blend)-d*blend)*(1.5/3.048);}

const divisions=Number(process.argv.find(a=>a.startsWith("--divisions="))?.split("=")[1]||24);
if(![8,16,24,32].includes(divisions))throw Error("Supported fixed subdivisions: 8,16,24,32");
const chunks=new Map();
for(const face of faces){const p=face.points[0],key=Math.floor(p.x/512)+','+Math.floor(p.y/256);if(!chunks.has(key))chunks.set(key,[]);chunks.get(key).push(face);}
chunks.set("water",faces);
const manifest=[];let total=0;
for(const [key,group] of chunks){
 const geometry=new THREE.BufferGeometry();updateSurfaceBuffers(geometry,group,THREE,()=>{},false,key==="water"?8:divisions,true);
 const source=geometry.getAttribute('position').array,out=new Float32Array(source.length),normals=new Float32Array(source.length);
 for(let i=0;i<source.length;i+=3){const x=source[i]*1.5/64,z=source[i+1]*Math.sqrt(3)*.75/31.5;out[i]=x;out[i+1]=height(x,z);out[i+2]=z;const nx=-(height(x+.125,z)-height(x-.125,z))/.25,nz=-(height(x,z+.125)-height(x,z-.125))/.25,l=Math.hypot(nx,1,nz);normals[i]=nx/l;normals[i+1]=1/l;normals[i+2]=nz/l;}
 const index=new Int32Array(geometry.index.array),name=key==='water'?'snow-surface':'snow-chunk-'+key.replace(',','_')+(divisions===8?'':'-d'+divisions);
 fs.writeFileSync(dir+'/'+name+'.bin',Buffer.from(out.buffer));fs.writeFileSync(dir+'/'+name+'-normal.bin',Buffer.from(normals.buffer));fs.writeFileSync(dir+'/'+name+'-index.bin',Buffer.from(index.buffer));
 if(key!=="water")manifest.push(name);total+=index.length/3;geometry.dispose();
}
fs.writeFileSync(dir+'/snow-chunks.json',JSON.stringify(manifest));console.log('SOURCE_SNOW_SURFACE_PASS',faces.length,'faces',manifest.length,'fixed chunks',total,'triangles');

