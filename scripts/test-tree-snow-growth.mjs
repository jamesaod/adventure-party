import assert from 'node:assert/strict';
import {volumeSnow} from './object-snow-volume.mjs';
import {compactSnow,reconstructSnow} from './object-snow-surface.mjs';
const step=.0125,nx=29,nz=29,lo=[-.175,-.1,-.175],sites=[],columns=Array.from({length:nx*nz},()=>[]),half=.01875,triangles=[];
for(let z=0;z<nz;z++)for(let x=2;x<nx-2;x++)if(Math.abs(lo[2]+z*step)<=half){const s={x,z,y:0,n:[0,1,0],exposure:1,thickness:.025};sites.push(s);columns[z*nx+x].push({y:-.025,n:[0,-1,0]},{y:0,n:[0,1,0],site:s});}
for(const [y,ny] of [[0,1],[-.025,-1]])for(const p of [[[-.15,y,-half],[.15,y,half],[.15,y,-half]],[[-.15,y,-half],[-.15,y,half],[.15,y,half]]])triangles.push({p,n:[0,ny,0]});
let previous=0;for(const target of [.0001,.0003,.0008]){const r=volumeSnow({sites,columns,triangles,lo,nx,nz,step,target,scale:1,seed:902});assert(Math.abs(r.volume-target)<1e-7);const mesh=reconstructSnow(compactSnow(r.tris,step*2),(x,z,base)=>base,{passes:2}).tris;assert(mesh.length>0&&mesh.flat(2).every(Number.isFinite));let height=0;for(const tri of mesh)for(const p of tri){height=Math.max(height,p[1]);assert(p[6]<=p[1]+1e-6);}assert(height>previous);previous=height;console.log('NARROW_BRANCH_GROWTH',target,height,mesh.length);}
console.log('TREE_SNOW_GROWTH_PASS narrow support, continued deposition, compact surface, rising visible height');
