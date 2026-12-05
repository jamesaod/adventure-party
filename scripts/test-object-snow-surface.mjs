import assert from 'node:assert/strict';
import {reconstructSnow} from './object-snow-surface.mjs';
const vertex=(x,y,z)=>[x,y,z,0,1,0,0,y];
// A supported strip with a deliberately stair-stepped open contour.
const tris=[];for(let i=0;i<12;i++){const w=i%2?.8:1.2,next=(i+1)%2?.8:1.2;const a=vertex(i,.2,0),b=vertex(i+1,.2,0),c=vertex(i,.2,w),d=vertex(i+1,.2,next);tris.push([a,b,c],[b,d,c]);}
const result=reconstructSnow(tris,()=>0,{passes:6});
assert.equal(result.tris.length,tris.length);assert.equal(result.unsupported,0);
for(const p of result.tris.flat()){assert(p.every(Number.isFinite));assert.equal(p[6],0);assert(Math.abs(p[7]-p[1])<1e-9);assert(Math.abs(Math.hypot(...p.slice(3,6))-1)<1e-9);}
const jagged=points=>points.slice(1,-1).reduce((sum,p,i)=>sum+Math.abs(points[i][2]-2*p[2]+points[i+2][2]),0);
const edge=[...new Map(result.tris.flat().filter(p=>p[2]>.3).map(p=>[p[0],p])).values()].sort((a,b)=>a[0]-b[0]);
assert(jagged(edge)<jagged(Array.from({length:13},(_,i)=>vertex(i,.2,i%2?.8:1.2)))*.5);
const floating=reconstructSnow([[vertex(0,.4,0),vertex(1,.4,0),vertex(0,.4,1)]],()=>null);
assert.equal(floating.tris.length,0,'Unsupported floating snow must not survive reconstruction');
console.log('OBJECT_SNOW_SURFACE_PASS smooth contour, finite unit normals, exact support, floating-face rejection');
