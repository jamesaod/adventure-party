import * as T from '../assets/vendor/three/three.module.min.js';
let source;
export function gateSites(map){
 return Object.entries(map.forts||{}).filter(([,k])=>k==='gateEW'||k==='gateNS').map(([key,k])=>{
  const [x,z]=key.split(',').map(Number);
  return {id:'gate:'+key,x,z,dx:k==='gateEW'?1:0,dz:k==='gateNS'?1:0};
 });
}
export async function loadGate(map){
 if(!gateSites(map).length)return [];
 if(!source)source=new Promise((resolve,reject)=>{
  const host=globalThis.chrome?.webview;
  if(!host)return reject(Error('Open the installed exploration editor to generate gates.'));
  const timeout=setTimeout(()=>finish(null,'Gate generator timed out.'),52000);
  function finish(data,error){
   clearTimeout(timeout);host.removeEventListener('message',receive);
   if(error)reject(Error(error));else resolve(data);
  }
  function receive({data}){
   if(typeof data!=='string')return;
   if(data.startsWith('gate-error:'))finish(null,data.slice(11));
   if(data.startsWith('gate:'))try{finish(JSON.parse(data.slice(5)))}catch(e){finish(null,e.message)}
  }
  host.addEventListener('message',receive);host.postMessage('create-gate');
 }).catch(e=>{source=null;throw e});
 return source;
}
const decode=s=>Uint8Array.from(atob(s),c=>c.charCodeAt(0)).buffer;
export function placeGates(scene,map,cell,parts,cut=false){
 const leaves=new Map(),sites=gateSites(map);
 if(!sites.length)return leaves;
 const matrices=sites.map(({x,z,dz})=>new T.Matrix4().makeRotationY(dz*Math.PI/2).setPosition(x*cell,0,z*cell));
 for(const [kind,upper,v,i] of parts){
  if(cut&&upper)continue;
  const raw=new T.BufferGeometry();
  raw.setAttribute('position',new T.BufferAttribute(new Float32Array(decode(v)),3));
  raw.setIndex(new T.BufferAttribute(new Uint32Array(decode(i)),1));
  const g=raw.toNonIndexed();g.computeVertexNormals();
  const color=kind==='Roof'?0x566679:kind.startsWith('Beam')?0x533628:kind.startsWith('Stone')?0x968776:upper?0xd1b995:0xaa9b86;
  const mesh=new T.InstancedMesh(g,new T.MeshStandardMaterial({color,side:T.DoubleSide}),sites.length);
  matrices.forEach((m,j)=>mesh.setMatrixAt(j,m));
  mesh.userData.gallery=upper;
  mesh.name='CreateGate';mesh.castShadow=mesh.receiveShadow=true;scene.add(mesh);
 }
 const bars=new T.BoxGeometry(),metal=new T.MeshStandardMaterial({color:0x49362b,roughness:.7});
 sites.forEach(({id},i)=>{
  const pieces=[];
  for(let j=-5;j<=5;j++)pieces.push([j*.284,2,0,.118,4,.16]);
  for(let j=0;j<7;j++)pieces.push([0,.24+j*.54,.02,3.19,.125,.19]);
  // A grille just inside each arch keeps the closure visible from both approaches.
  const rails=pieces.splice(0);
  for(const side of [-1,1])for(const [x,y,z,w,h,d] of rails)pieces.push([x,y,z+side*1.30,w,h,d]);
  const leaf=new T.InstancedMesh(bars,metal,pieces.length);
  pieces.forEach(([x,y,z,w,h,d],j)=>leaf.setMatrixAt(j,new T.Matrix4().makeScale(w,h,d).setPosition(x,y,z)));
  leaf.applyMatrix4(matrices[i]);leaf.userData.gate=id;
  leaf.castShadow=leaf.receiveShadow=true;scene.add(leaf);leaves.set(id,leaf);
 });
 return leaves;
}
// Staggered hex centres can sit on the exact boundary of an open arch.
// Give their movement cores clearance only at the two inside pier corners.
// The flank squares themselves remain void. Retain the physical sight lines.
export function gateTerrain(terrain,sites){
 const corners=new Map();
 for(const {x,z,dx,dz} of sites)for(const side of [-1,1])for(const end of [-1,1]){
  const u=x+(side*dx+end*dz)*.5,v=z+(side*dz+end*dx)*.5;
  const p=terrain.project(u,v);
  corners.set(p.x+','+p.y,terrain.project(u+side*dx*.33,v+side*dz*.33));
 }
 const shift=p=>corners.get(p.x+','+p.y)||p;
 return {...terrain,walls:terrain.walls.map(w=>w.id.startsWith('edge-')&&!w.openings.length?{...w,a:shift(w.a),b:shift(w.b)}:w)};
}
