import assert from 'node:assert/strict';
import {volumeSnow} from './object-snow-volume.mjs';
const step=.0125,nx=25,nz=25,lo=[-.15,-.1,-.15],sites=[],columns=Array.from({length:nx*nz},()=>[]);
for(let z=0;z<nz;z++)for(let x=0;x<nx;x++){
 const s={x,z,y:0,n:[0,1,0],exposure:1,thickness:.08};if(x>0&&z>0&&x<nx-1&&z<nz-1)sites.push(s);
 columns[z*nx+x].push({y:-.08,n:[0,-1,0]},{y:0,n:[0,1,0],site:s});
}
const triangles=[];for(const [y,ny] of [[0,1],[-.08,-1]])for(const p of [[[-.15,y,-.15],[.15,y,.15],[.15,y,-.15]],[[-.15,y,-.15],[-.15,y,.15],[.15,y,.15]]])triangles.push({p,n:[0,ny,0]});
let previous=0;for(const target of [.0005,.001,.002]){
 const r=volumeSnow({sites,columns,triangles,lo,nx,nz,step,target,scale:1,seed:901});
 assert(r.volume>previous);assert(Math.abs(r.volume-target)<1e-8,'Stable broad support must accept successive doses');assert(r.tris.length>0);assert(r.tris.flat(2).every(Number.isFinite));previous=r.volume;
}
console.log('OBJECT_SNOW_VOLUME_PASS sustained deposition, bounded incident mass, finite extracted surface');
