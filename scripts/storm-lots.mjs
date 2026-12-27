// Derive accessible frontages from Stormbloom's original polygons. Coordinates in metres.
import fs from 'node:fs';
const path=new URL('../native/godot/',import.meta.url);
const f=Object.fromEntries(JSON.parse(fs.readFileSync(new URL('stormbloom.json',path))).features.map(v=>[v.id,v]));
const ring=p=>p.map(([x,y])=>[x*.5,-y*.5]);
const lots=f.buildings.coordinates.map(([p])=>ring(p));
const roads=f.roads.geometries.map(l=>ring(l.coordinates)),water=ring(f.water.coordinates[0][0]);
const sub=([x,y],[u,v])=>[x-u,y-v],add=([x,y],[u,v],t=1)=>[x+u*t,y+v*t];
const dot=([x,y],[u,v])=>x*u+y*v;
const dist=(p,q)=>Math.hypot(...sub(p,q));
const edges=p=>p.map((a,i)=>[a,p[(i+1)%p.length]]);
function gap(p,[a,b]){
 const d=sub(b,a);
 return dist(p,add(a,d,Math.min(1,Math.max(0,dot(sub(p,a),d)/dot(d,d)))));
}
const lanes=roads.flatMap(r=>edges(r).slice(0,-1));
const key=p=>p.join(',');
const coast=new Set(water.map(key)),gates=new Set(roads.flat().map(key));
const walls=[];
for(const w of f.walls.geometries)for(let [a,b] of edges(ring(w.coordinates[0]))){
 if(coast.has(key(a))&&coast.has(key(b)))continue;
 const len=dist(a,b),d=sub(b,a);
 if(gates.has(key(a)))a=add(a,d,4.5/len);
 if(gates.has(key(b)))b=add(b,d,-4.5/len);
 walls.push([a,b]);
}
const N=4200,S=4,O=2100,grid=new Uint8Array(N*N);
const cell=([x,y])=>Math.round(x*S)+O+N*(Math.round(y*S)+O);
function mark(p,r,fill){
 const xs=p.map(a=>a[0]),ys=p.map(a=>a[1]),segments=edges(p);
 for(let j=Math.floor((Math.min(...ys)-r)*S);j<=Math.ceil((Math.max(...ys)+r)*S);j++){
  if(j+O<0||j+O>=N)continue;
  const y=j/S;
  for(let i=Math.max(-O,Math.floor((Math.min(...xs)-r)*S));i<=Math.min(O-1,Math.ceil((Math.max(...xs)+r)*S));i++){
   const x=i/S;
   let inside=false;
   for(const [[u,v],[w,z]] of segments){
    if(fill&&(v>y)!=(z>y)&&x<(w-u)*(y-v)/(z-v)+u)inside=!inside;
    const a=w-u,b=z-v,t=Math.min(1,Math.max(0,((x-u)*a+(y-v)*b)/(a*a+b*b)));
    if((x-u-t*a)**2+(y-v-t*b)**2<r*r){inside=true;break}
   }
   if(inside)grid[(j+O)*N+i+O]=1;
  }
 }
}
for(const p of lots)mark(p,.58,true);
for(const seg of walls)mark(seg,1.55,false);
for(const seg of edges(water))mark(seg,.58,false);
const queue=new Int32Array(N*N);
let tail=1;queue[0]=cell([0,0]);grid[queue[0]]=2;
for(let head=0;head<tail;head++){
 const k=queue[head];
 if(k<N||k>=N*(N-1)||k%N===0||k%N===N-1)continue;
 for(const n of [k-1,k+1,k-N,k+N])if(!grid[n]){queue[tail++]=n;grid[n]=2}
}
const clear=p=>grid[cell(p)]===2;
const fronts=lots.map(p=>edges(p).map(([a,b])=>{
 const d=sub(b,a),len=dist(a,b),normal=[d[1]/len,-d[0]/len];
 return [.22,.5,.78].some(t=>clear(add(add(a,d,t),normal,.95)));
}));
const perimeter=lots.map(edges);
const assignments=lots.map((p,id)=>{
 let best=-Infinity,door=null;
 const segments=edges(p);
 const nearby=perimeter.flatMap((es,j)=>j===id?[]:es.filter(seg=>p.some(pt=>gap(pt,seg)<4)));
 for(const [side,[a,b]] of segments.entries()){
  const len=dist(a,b),d=sub(b,a),normal=[d[1]/len,-d[0]/len];
  for(let k=0;k<=40;k++){
   const t=.5+(k%2?1:-1)*Math.ceil(k/2)*.022;
   if(len*Math.min(t,1-t)<1.02)continue;
   const c=add(a,d,t);
   const depth=Math.min(...segments.filter((_,i)=>i!==side).map(seg=>gap(add(c,normal,-1.6),seg)));
   if(depth<.8)continue;
   const front=add(c,normal,1);
   if(!clear(front)||!clear(add(c,normal,.77)))continue;
   if(nearby.some(seg=>gap(c,seg)<.83||gap(add(c,normal,.44),seg)<.58))continue;
   let space=1;
   while(space<8&&clear(add(c,normal,space+.25)))space+=.25;
   const road=Math.min(...lanes.map(seg=>gap(front,seg)));
   const score=space+Math.min(depth,4)+Math.min(len,14)*.17-7*Math.abs(t-.5)+Math.max(0,7-road);
   if(score>best){door=[side,t];best=score}
  }
 }
 if(!door)console.log('unreachable',id);
 return door;
});
const trees=[];
let seed=123;
const rand=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296);
for(let i=0;i<14000;i++){
 const p=[rand()*400-302,rand()*620-308];
 if(!clear(p)||trees.some(q=>dist(q,p)<10)||lanes.some(seg=>gap(p,seg)<3.6))continue;
 if(!Array.from({length:12},(_,j)=>add(p,[Math.cos(j*.524),Math.sin(j*.524)],3.1)).every(clear))continue;
 if(Math.hypot(...p)<28||p[0]>12||(!lanes.some(seg=>gap(p,seg)<11)&&rand()<.92))continue;
 trees.push(p);
}
console.log(assignments.filter(Boolean).length,'frontages',trees.length,'trees');
if(assignments.some(x=>!x))throw Error("Missing door");
fs.writeFileSync(new URL('storm_lots.json',path),JSON.stringify({assignments,walls,trees,fronts}));

