import fs from 'node:fs';
import assert from 'node:assert/strict';
const out='native/godot/generated/snow-methods';fs.mkdirSync(out,{recursive:true});
const seg=JSON.parse(fs.readFileSync('native/godot/generated/branch-pillow/fixture.json'));
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x)),dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),sub=(a,b)=>a.map((v,i)=>v-b[i]),add=(a,b)=>a.map((v,i)=>v+b[i]),mul=(a,s)=>a.map(v=>v*s),mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],norm=a=>mul(a,1/Math.max(1e-12,Math.hypot(...a)));
const smin=(a,b,k)=>Math.min(a,b)-Math.pow(Math.max(k-Math.abs(a-b),0)/k,2)*k*.25;
function wood(p){let d=10;for(let s of seg){let v=sub(s.b,s.a),t=clamp(dot(sub(p,s.a),v)/dot(v,v),0,1),r=s.r0+(s.r1-s.r0)*t;d=smin(d,Math.hypot(...sub(p,mix(s.a,s.b,t)))-r,.07);}return d;}
const gradient=(fn,p,e=.002)=>norm([0,1,2].map(i=>{let a=[...p],b=[...p];a[i]+=e;b[i]-=e;return fn(a)-fn(b)}));
function writeMesh(name,triangles,fn=null){let floats=[];for(let tri of triangles){let face=norm(cross(sub(tri[2],tri[0]),sub(tri[1],tri[0])));for(let p of tri)floats.push(...p,...(fn?gradient(fn,p):face),(p[0]+2.75)/5.5,(p[2]+2.75)/5.5);}assert(floats.every(Number.isFinite));fs.writeFileSync(out+'/'+name+'.bin',Buffer.from(new Float32Array(floats).buffer));return triangles.length;}
// Common continuous wood: implicit union, polygonized once. All four methods use this exact surface.
const lo=[-2.15,.65,-1.15],step=.025,nx=164,ny=62,nz=104,idx=(x,y,z)=>(z*ny+y)*nx+x,point=(x,y,z)=>[lo[0]+x*step,lo[1]+y*step,lo[2]+z*step];
let staticPhi=new Float32Array(nx*ny*nz);for(let z=0;z<nz;z++)for(let y=0;y<ny;y++)for(let x=0;x<nx;x++)staticPhi[idx(x,y,z)]=wood(point(x,y,z));
function sample(f,p){let q=p.map((v,i)=>(v-lo[i])/step),a=q.map(Math.floor),t=q.map((v,i)=>v-a[i]);if(a.some((v,i)=>v<0||v>=[nx,ny,nz][i]-1))return wood(p);let v=0;for(let z=0;z<2;z++)for(let y=0;y<2;y++)for(let x=0;x<2;x++)v+=f[idx(a[0]+x,a[1]+y,a[2]+z)]*(x?t[0]:1-t[0])*(y?t[1]:1-t[1])*(z?t[2]:1-t[2]);return v;}
function meshField(f,onlySnow=false){const c=[[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]],ts=[[0,5,1,6],[0,1,2,6],[0,2,3,6],[0,3,7,6],[0,7,4,6],[0,4,5,6]],es=[[0,1],[0,2],[0,3],[1,2],[1,3],[2,3]],tris=[];
for(let z=0;z<nz-1;z++)for(let y=0;y<ny-1;y++)for(let x=0;x<nx-1;x++){let vs=c.map(a=>f[idx(x+a[0],y+a[1],z+a[2])]);if(vs.every(v=>v>=0)||vs.every(v=>v<0))continue;let ps=c.map(a=>point(x+a[0],y+a[1],z+a[2]));for(let t of ts){let poly=[];for(let [i,j]of es){let a=t[i],b=t[j];if((vs[a]<0)!=(vs[b]<0))poly.push(mix(ps[a],ps[b],vs[a]/(vs[a]-vs[b])));}if(poly.length<3)continue;let m=poly.reduce((a,p)=>add(a,mul(p,1/poly.length)),[0,0,0]);if(onlySnow&&wood(m)<.002)continue;let n=gradient(p=>sample(f,p),m),u=norm(sub(poly[0],m)),v=cross(n,u);poly.sort((a,b)=>Math.atan2(dot(sub(a,m),v),dot(sub(a,m),u))-Math.atan2(dot(sub(b,m),v),dot(sub(b,m),u)));for(let j=1;j<poly.length-1;j++)tris.push([poly[0],poly[j+1],poly[j]]);}}return tris;}
let report={methods:[],woodTriangles:writeMesh('wood',meshField(staticPhi),wood)};
// Surface parameterization: one non-overlapping XZ chart over this branch's continuous upper envelope.
const N=221,dx=5.5/(N-1),base=new Float32Array(N*N).fill(-10),up=new Float32Array(N*N),valid=[],pos=i=>[-2.75+(i%N)*dx,base[i],-2.75+Math.floor(i/N)*dx];
for(let z=0;z<N;z++)for(let x=0;x<N;x++){let p=[-2.75+x*dx,2.1,-2.75+z*dx];for(let k=0;k<90&&p[1]>.65;k++){let d=wood(p);if(d<.0003){let i=z*N+x;base[i]=p[1];up[i]=Math.max(0,gradient(wood,p)[1]);valid.push(i);break;}p[1]-=Math.max(.002,d*.8);}}
let surface=[];for(let z=0;z<N-1;z++)for(let x=0;x<N-1;x++){let i=z*N+x;for(let ids of [[i,i+1,i+N],[i+1,i+N+1,i+N]])if(ids.every(j=>base[j]>0))surface.push(ids.map(pos));}
report.surfaceTriangles=writeMesh('surface',surface,wood);
let atlas=new Float32Array(N*N*4);for(let i of valid){atlas[i*4]=base[i];atlas[i*4+1]=up[i];atlas[i*4+2]=1;atlas[i*4+3]=.25;}fs.writeFileSync(out+'/surface.rgba.bin',Buffer.from(atlas.buffer));
let seed=314159;const rnd=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
const levels=[.03,.08,.16];
// Fearing: launch-site flutter paths, projected-area deposition, then conservative downhill redistribution.
const exposure=new Float32Array(N*N);for(let i of valid){let p=pos(i),hits=0;for(let k=0;k<24;k++){let q=add(p,[0,.008,0]),blocked=false;for(let a=0;a<24;a++){q=add(q,[(rnd()-.5)*.012,.025,(rnd()-.5)*.012]);if(wood(q)<0){blocked=true;break;}}if(!blocked)hits++;}exposure[i]=hits/24;}
let mass=new Float64Array(N*N),shed=0,input=0,previous=0;
for(let level=0;level<levels.length;level++){let start=performance.now(),depth=levels[level];for(let i of valid){let d=(depth-previous)*exposure[i];mass[i]+=d;input+=d;}previous=depth;
for(let pass=0;pass<100;pass++){let moved=0,order=[...valid].sort((a,b)=>(base[b]+mass[b])-(base[a]+mass[a]));for(let i of order){if(mass[i]<1e-7)continue;for(let off of [-1,1,-N,N]){let j=i+off;if(j<0||j>=mass.length)continue;let excess=base[i]+mass[i]-(base[j]+mass[j])-dx*Math.tan(55*Math.PI/180);if(excess<=0)continue;let amount=Math.min(mass[i],excess*.22);mass[i]-=amount;moved+=amount;if(base[j]>0)mass[j]+=amount;else shed+=amount;}}if(moved<1e-6)break;}
let total=valid.reduce((s,i)=>s+mass[i],0);assert(Math.abs(total+shed-input)<1e-7,'Fearing mass conservation');let h=p=>{let x=clamp(Math.round((p[0]+2.75)/dx),0,N-1),z=clamp(Math.round((p[2]+2.75)/dx),0,N-1);return mass[z*N+x];};let tris=surface.filter(t=>t.some(p=>h(p)>.0003)).map(t=>t.map(p=>[p[0],p[1]+h(p)+.0006,p[2]]));
// Smooth vertex normals from the neighboring retained snow heights (no cosmetic blobs).
let heightFn=p=>{let x=clamp(Math.round((p[0]+2.75)/dx),1,N-2),z=clamp(Math.round((p[2]+2.75)/dx),1,N-2),i=z*N+x;return p[1]-base[i]-mass[i];};
let data=[];for(let t of tris)for(let p of t){let i=clamp(Math.round((p[2]+2.75)/dx),1,N-2)*N+clamp(Math.round((p[0]+2.75)/dx),1,N-2);let h0=base[i]+mass[i];let get=j=>base[j]>0?base[j]+mass[j]:h0;let n=norm([get(i-1)-get(i+1),2*dx,get(i-N)-get(i+N)]);data.push(...p,...n,(p[0]+2.75)/5.5,(p[2]+2.75)/5.5);}fs.writeFileSync(out+'/fearing-'+level+'.bin',Buffer.from(new Float32Array(data).buffer));report.methods.push({method:'Fearing',level,depth,triangles:tris.length,buildMs:performance.now()-start,inputVolume:input*dx*dx,retainedVolume:total*dx*dx,shedVolume:shed*dx*dx});}
// Hinks/Museth: independent static/dynamic fields; incoming packages, sliding to stable normals, local parabolic-linear propagation.
let dynamicPhi=staticPhi.slice(),packages=0,accepted=0; // Bounded calm-weather package trial; remainder transport is not yet implemented.
const r=.09,alpha=.8,AOR=(26.1418/8.5*5)*Math.PI/180;
for(let level=0;level<levels.length;level++){let start=performance.now(),goal=Math.round(levels[level]*18000);while(packages<goal){packages++;let p=[-2.05+rnd()*4.05,2.12,-1.1+rnd()*2.5],hit=false;for(let k=0;k<120&&p[1]>.68;k++){let d=sample(dynamicPhi,p);if(d<.002){hit=true;break;}p[1]-=Math.max(.003,d*.65);}if(!hit)continue;let n=gradient(q=>sample(dynamicPhi,q),p);for(let k=0;k<24&&n[1]<Math.sin(AOR);k++){let tangent=sub([0,-1,0],mul(n,-n[1]));p=add(p,mul(norm(tangent),.015));p=sub(p,mul(n,sample(dynamicPhi,p)));n=gradient(q=>sample(dynamicPhi,q),p);}if(n[1]<Math.sin(AOR))continue;
let h=Math.min(r,r*Math.tan(Math.asin(clamp(n[1],0,1))-AOR));if(h<.002)continue;
let u=norm(cross(n,Math.abs(n[0])<.8?[1,0,0]:[0,0,1])),v=cross(n,u),center=[...p];
// Retreat until the tangent-circle boundary is inside the existing dynamic surface.
for(let pass=0;pass<12;pass++){let maxD=0;for(let a=0;a<12;a++){let q=add(center,add(mul(u,r*Math.cos(a*Math.PI/6)),mul(v,r*Math.sin(a*Math.PI/6))));maxD=Math.max(maxD,sample(dynamicPhi,q));}if(maxD<.001)break;center=sub(center,mul(n,Math.min(maxD,.025)));}
if(Math.hypot(...sub(p,center))>r)continue;accepted++;let a=center.map((v,i)=>Math.max(0,Math.floor((v-r*1.6-lo[i])/step))),b=center.map((v,i)=>Math.min([nx,ny,nz][i]-1,Math.ceil((v+r*1.6-lo[i])/step)));
for(let z=a[2];z<=b[2];z++)for(let y=a[1];y<=b[1];y++)for(let x=a[0];x<=b[0];x++){let q=sub(point(x,y,z),center),along=dot(q,n),rad=Math.sqrt(Math.max(0,dot(q,q)-along*along));if(rad>r)continue;let shape=rad<alpha*r?-h/(2*alpha*r*r)*rad*rad+h*(1-alpha/2):h*(1-rad/r);let phi=Math.max(along-shape,-along-r*.25,rad-r);let i=idx(x,y,z);dynamicPhi[i]=Math.min(dynamicPhi[i],phi);}}
let tris=meshField(dynamicPhi,true);assert(tris.length>0);let triangles=writeMesh('hinks-'+level,tris,p=>sample(dynamicPhi,p));report.methods.push({method:'Hinks-Museth',level,depth:levels[level],triangles,buildMs:performance.now()-start,packages,accepted});}
report.chartSize=N;report.levels=levels;report.bounds={lo,step,nx,ny,nz};fs.writeFileSync(out+'/manifest.json',JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));
