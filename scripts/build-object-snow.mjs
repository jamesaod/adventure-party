// Shared incident-depth calibration for selectable, independent object-snow methods.
import fs from 'node:fs';
import {loadSnowSource} from './object-snow-source.mjs';
const KIND=process.env.OBJECT_SNOW_KIND||'maple';
import {reconstructSnow,compactSnow} from './object-snow-surface.mjs';
import {volumeSnow} from './object-snow-volume.mjs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const OUT=process.env.OBJECT_SNOW_OUTPUT||'native/godot/generated/object-snow';fs.mkdirSync(OUT,{recursive:true});
const SCALE=1.5/3.048,STEP=Number(process.env.OBJECT_SNOW_STEP||.0125),DEPTHS=[0,1,3,6,12,18];
const sub=(a,b)=>a.map((v,i)=>v-b[i]),dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],norm=a=>{let l=Math.hypot(...a);return a.map(v=>v/Math.max(l,1e-12))};
const surfaceMetrics={};
function meshWrite(name,tris){let volume=0;for(const [a,b,c] of tris){const area=Math.abs((b[0]-a[0])*(c[2]-a[2])-(b[2]-a[2])*(c[0]-a[0]))*.5;if(a[4]+b[4]+c[4]>.3)volume+=area*(a[7]+b[7]+c[7])/3;}surfaceMetrics[name]=volume*SCALE**3;let flat=[];for(let t of tris)for(let v of t)flat.push(...v);assert(flat.every(Number.isFinite));fs.writeFileSync(OUT+'/'+name+'.bin',Buffer.from(new Float32Array(flat).buffer));return tris.length;}
for(let seed of (process.argv[2]?[Number(process.argv[2])]:(KIND==='fir'?[1,2,3,4,5]:[5,12,23,37,51]))){
 let began=performance.now(),source=loadSnowSource(KIND,seed,SCALE),triangles=source.triangles,all=triangles.flatMap(t=>t.p),lo=[0,1,2].map(k=>Math.floor((Math.min(...all.map(p=>p[k]))-.25)/STEP)*STEP),hi=[0,1,2].map(k=>Math.max(...all.map(p=>p[k]))+.3),nx=Math.ceil((hi[0]-lo[0])/STEP),nz=Math.ceil((hi[2]-lo[2])/STEP),columns=Array.from({length:nx*nz},()=>[]);
 // Rasterize all real intersections; retain independent vertical layers, not only the highest branch.
 for(let t of triangles){let [a,b,c]=t.p,den=(b[2]-c[2])*(a[0]-c[0])+(c[0]-b[0])*(a[2]-c[2]);if(Math.abs(den)<1e-12)continue;let x0=Math.max(0,Math.floor((Math.min(a[0],b[0],c[0])-lo[0])/STEP)),x1=Math.min(nx-1,Math.ceil((Math.max(a[0],b[0],c[0])-lo[0])/STEP)),z0=Math.max(0,Math.floor((Math.min(a[2],b[2],c[2])-lo[2])/STEP)),z1=Math.min(nz-1,Math.ceil((Math.max(a[2],b[2],c[2])-lo[2])/STEP));for(let z=z0;z<=z1;z++)for(let x=x0;x<=x1;x++){let px=lo[0]+x*STEP,pz=lo[2]+z*STEP,u=((b[2]-c[2])*(px-c[0])+(c[0]-b[0])*(pz-c[2]))/den,v=((c[2]-a[2])*(px-c[0])+(a[0]-c[0])*(pz-c[2]))/den;if(u>=-1e-6&&v>=-1e-6&&u+v<=1.000001&&t.covered(u,v)){const y=u*a[1]+v*b[1]+(1-u-v)*c[1];columns[z*nx+x].push({y,n:t.n,triangle:t});if(t.foliage)columns[z*nx+x].push({y:y-STEP*1.5,n:[0,-1,0],triangle:t,underside:true});}}}
 let sites=[];for(let z=0;z<nz;z++)for(let x=0;x<nx;x++){let col=columns[z*nx+x];col.sort((a,b)=>a.y-b.y);for(let k=col.length-1;k>0;k--)if(Math.abs(col[k].y-col[k-1].y)<.0001)col.splice(k,1);for(let hit of col){if(hit.n[1]<=.1)continue;let s={x,z,y:hit.y,n:hit.n,thickness:hit.y-(col.filter(a=>a.y<hit.y).at(-1)?.y??hit.y-.02),mass:0,edges:[],exposure:hit===col.at(-1)?1:0};s.id=sites.length;hit.site=s;sites.push(s);}}
 const depositionSites=sites.slice(),settlementColumns=columns.map(col=>col.slice());
 function closest(x,z,y){if(x<0||z<0||x>=nx||z>=nz)return null;let best=null,dist=.085;for(let h of settlementColumns[z*nx+x])if(h.site&&Math.abs(h.y-y)<dist){best=h.site;dist=Math.abs(h.y-y);}return best;}
 // Bounded snow-only apron: deposited snow may bridge one voxel beyond each
 // side of a needle/branch, then a second voxel. These sites intercept no new
 // snowfall until it is transferred from real support; source alpha is unchanged.
 for(let pass=0;pass<2;pass++)for(const origin of sites.slice())for(const [dx,dz] of [[1,0],[-1,0],[0,1],[0,-1]]){
  const x=origin.x+dx,z=origin.z+dz;if(x<0||z<0||x>=nx||z>=nz||closest(x,z,origin.y))continue;
  const site={...origin,x,z,id:sites.length,exposure:0,mass:0,edges:[],virtual:true};sites.push(site);settlementColumns[z*nx+x].push({y:site.y,site});
 }
 function settledSupport(x,z,reference){const px=(x*SCALE-lo[0])/STEP,pz=(z*SCALE-lo[2])/STEP;let best=null,distance=Infinity;for(let dz=-1;dz<=1;dz++)for(let dx=-1;dx<=1;dx++){const q=closest(Math.round(px)+dx,Math.round(pz)+dz,reference*SCALE);if(!q)continue;const d=(q.x-px)**2+(q.z-pz)**2;if(d<distance&&d<2.1){distance=d;best=q.y/SCALE;}}return best;}
 for(let s of sites){for(let [dx,dz]of [[1,0],[-1,0],[0,1],[0,-1]])s.edges.push(closest(s.x+dx,s.z+dz,s.y));}
 function writeSurface(name,tris,passes){
  // Volumetric snow is supported by the connected union field, including earlier
  // deposits. Requiring wood under every surface vertex erases valid overhangs.
  const rounded=name.includes('-rounded-');
  if(rounded)tris=compactSnow(tris,STEP*2/SCALE);
  const surface=reconstructSnow(tris,rounded?((x,z,base)=>base):settledSupport,{passes});
  console.log('SURFACE',name,'input',tris.length,'output',surface.tris.length,'unsupported',surface.unsupported);
  return meshWrite(name,surface.tris);
 }

 const thickness=sites.filter(s=>s.exposure&&s.n[1]>.35).map(s=>s.thickness).sort((a,b)=>a-b);console.log('SUPPORT_THICKNESS', [0,.1,.5,.9,1].map(q=>thickness[Math.min(thickness.length-1,Math.floor(q*thickness.length))]));
 if(process.env.OBJECT_SNOW_STATS_ONLY)continue;
 const area=STEP*STEP;
 let report={version:3,seed,scale:SCALE,step:STEP,sites:sites.length,projectedArea:sites.reduce((v,s)=>v+s.exposure*area,0),levels:[]},previous=0,shed=0,input=0;
 // Method 2: Fearing neighbor transfer; method 3 receives the same incident depth.
 for(let inches of DEPTHS.slice(1)){
  let depth=inches*.0254*SCALE;for(let s of sites){let d=(depth-previous)*s.exposure;s.mass+=d;input+=d*area;}previous=depth;
  for(let pass=0;pass<65;pass++){let order=[...sites].sort((a,b)=>(b.y+b.mass)-(a.y+a.mass));let moved=0;for(let s of order)for(let n of s.edges){if(s.mass<1e-7)break;let excess=s.y+s.mass-(n?n.y+n.mass:s.y+Math.min(.15,Math.max(STEP*2,s.thickness*1.5)))-STEP*Math.tan(55*Math.PI/180);if(excess>0){let d=Math.min(s.mass,excess*.2);s.mass-=d;if(n)n.mass+=d;else shed+=d*area;moved+=d;}}if(moved<1e-5)break;}
  let retained=sites.reduce((v,s)=>v+s.mass*area,0);assert(Math.abs(retained+shed-input)<1e-7);
  function emit(method,heights){let out=[];for(let s of sites){let right=closest(s.x+1,s.z,s.y),up=closest(s.x,s.z+1,s.y),diag=closest(s.x+1,s.z+1,s.y);for(let t of [[s,right,up],[right,diag,up]]){if(t.some(v=>!v)||t.every(v=>heights[v.id]<.0001))continue;let verts=t.map(v=>{let n=v.n;let l=closest(v.x-1,v.z,v.y),r=closest(v.x+1,v.z,v.y),b=closest(v.x,v.z-1,v.y),f=closest(v.x,v.z+1,v.y);if(l&&r&&b&&f)n=norm([l.y+heights[l.id]-r.y-heights[r.id],STEP*2,b.y+heights[b.id]-f.y-heights[f.id]]);return [(lo[0]+v.x*STEP)/SCALE,(v.y+heights[v.id]+.0005)/SCALE,(lo[2]+v.z*STEP)/SCALE,...n,v.y/SCALE,heights[v.id]/SCALE];});out.push(verts);}}return writeSurface(`${KIND}-${seed}-${method}-${inches}`,out,6);}
  let b=emit('settled',sites.map(s=>s.mass));let result=volumeSnow({sites:depositionSites,columns,triangles,lo,nx,nz,step:STEP,target:input,scale:SCALE,seed:seed*7919});console.log('VOLUME',retained,result.volume,result.accepted,result.attempts,result.tris.length);assert(result.volume>=0&&result.volume<=input+1e-7,'Volumetric retained mass must not exceed deposited mass');let c=writeSurface(`${KIND}-${seed}-rounded-${inches}`,result.tris,2);assert(b>0&&c>0,'Snow must be visible');report.levels.push({inches,inputVolume:input,retainedVolume:retained,shedVolume:shed,roundedVolume:result.volume,roundedUnretainedVolume:Math.max(0,input-result.volume),packages:result.accepted,settledTriangles:b,roundedTriangles:c,settledRenderedVolume:surfaceMetrics[`${KIND}-${seed}-settled-${inches}`],roundedRenderedVolume:surfaceMetrics[`${KIND}-${seed}-rounded-${inches}`]});
 }
 report.equivalence="Same incident snowfall depth; retained volumes differ by method";report.sourceHashes={};for(let inputPath of source.sources)report.sourceHashes[inputPath]=createHash("sha256").update(fs.readFileSync(inputPath)).digest("hex");report.buildMs=performance.now()-began;fs.writeFileSync(OUT+`/${KIND}-${seed}.json`,JSON.stringify(report,null,2));console.log(JSON.stringify(report));
}
