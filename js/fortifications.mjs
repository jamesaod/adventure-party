// Grid adaptation of IRCSS TownWall and WallTowerround. Distances in metres.
import * as T from '../assets/vendor/three/three.module.min.js';
import stones from './ircss-fieldstone.mjs';
import {edgeAtSide,edgeKey} from './exploration-edges.mjs?v=R238C278';

import {gateSites} from './gatehouse.mjs';
export function placeForts(scene,map,cell,backing,cut=false){
 const piers=new Set();
 for(const {x,z,dx,dz} of gateSites(map))for(const sign of [-1,1])piers.add((x+sign*dx)+','+(z+sign*dz));
 const cells=new Map(),batches=new Map();
 for(const [id,kind] of Object.entries(map.forts||{})){
  const [x,z]=id.split(',').map(Number);
  if(map.grid[z]?.[x]!=='#'||!['tower','rampart'].includes(kind))continue;
  cells.set(id,{x,z,kind});
  for(const side of 'nesw'){
   const key=edgeKey(edgeAtSide(x,z,side));
   backing.add(key);backing.add('edge-'+key);
  }
 }
 const color=new T.Color(),matrix=new T.Matrix4();
 function add(key,x,y,z,w,h,d,yaw,tint){
  if(!batches.has(key))batches.set(key,[]);
  matrix.makeRotationY(yaw).scale(new T.Vector3(w,h,d)).setPosition(x,y,z);
  batches.get(key).push([matrix.clone(),color.set(tint).clone()]);
 }
 const base=0x978977,cap=0xc4b69d,trim=0x776959;
 for(const {x,z,kind} of cells.values()){
  if(piers.has(x+','+z))continue;
  const X=x*cell,Z=z*cell,r=cell/2,tower=kind==='tower',H=cut?1:tower?6:3.4;
  let seed=(x*73856093^z*19349663)>>>0;
  const rand=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296);
  const solid=(y,h,radius,tint)=>add(tower?'round':'box',X,y,Z,2*radius,h,2*radius,0,tint);
  solid(H/2,H,r,base);
  solid(.13,.26,r+.045,trim);
  if(!cut){
   solid(H-.22,.18,r+.09,trim);
   solid(H-.06,.16,r+(tower?.4:.13),cap);
   if(tower)solid(1.1,.12,r+.04,cap);
  }
  const panels=tower?24:4;
  for(let j=0;j<panels;j++){
   const a=j*2*Math.PI/panels,s=Math.sin(a),c=Math.cos(a);
   const neighbor=cells.get((x+Math.round(s))+','+(z+Math.round(c)));
   if(!tower&&neighbor){
    // A flat end only touches the round shaft at its centre. Seat a
    // narrower return inside the shaft, clear of the outer corner.
    if(neighbor.kind==='tower'){
     const bridge=(y,h,width,tint)=>add('box',X+s*r*1.25,y,Z+c*r*1.25,width,h,r*.7,a,tint);
     bridge(H/2,H-.01,cell*.78,base);
     if(!cut){
      bridge(H-.22,.17,cell*.84,trim);
      bridge(H-.06,.15,cell*.86,cap);
      bridge(H+.21,.41,cell*.78,base);
     }
    }
    continue;
   }
   const at=(key,u,y,d,w,h,t,tint)=>add(key,X+c*u+s*d,y,Z-s*u+c*d,w,h,t,a,tint);
   const reach=tower?r+.23:r-.07;
   const width=tower?2*reach*Math.tan(Math.PI/panels):cell;
   if(!cut){
    at('box',0,H+.21,reach,width,.42,.32,base);
    if(tower){
     if(j%2===0){
      at('box',0,H+.71,reach,width*1.1,.58,.36,cap);
      at('box',0,H-.42,r+.12,.21,.55,.26,trim);
     }
     if(j%4===0)at('box',0,H-1.46,r+.005,.105,.67,.028,0x332e29);
    }else{
     for(const u of [-1,0,1]){
      at('box',u,H+.71,reach,.55,.58,.36,cap);
      at('box',u,H-.44,r+.04,.24,.38,.22,trim);
     }
    }
   }
   // Stagger dense embedded Set2 stones. Leave the corner and deck bands clear.
   const face=tower?r*Math.cos(Math.PI/panels):r;
   const cols=tower?1:7;
   for(let row=0;row*.31+.56<H-.34;row++)for(let k=0;k<cols;k++){
    const u=tower?0:(k-3+(row%2?.18:-.18))*.406;
    const y=.45+row*.31+rand()*.04;
    if(tower&&(Math.abs(y-1.1)<.18||j%4===0&&Math.abs(y-H+1.46)<.49))continue;
    const tone=[0x857967,0xaea18b,0x9c907f,0xb3a38a][Math.floor(rand()*4)];
    at(Math.floor(rand()*stones.length),u,y,face-.008,.18+rand()*.045,.13+rand()*.036,.068,tone);
   }
  }
 }
 const mat=new T.MeshStandardMaterial({roughness:.95});
 for(const [key,items] of batches){
  let g;
  if(key==='box')g=new T.BoxGeometry();
  else if(key==='round')g=new T.CylinderGeometry(.5,.5,1,24,1,false,-Math.PI/24);
  else{
   const [v,idx]=stones[key],raw=new T.BufferGeometry();
   raw.setAttribute('position',new T.Float32BufferAttribute(v,3));raw.setIndex(idx);
   g=raw.toNonIndexed();g.computeVertexNormals();
  }
  const mesh=new T.InstancedMesh(g,mat,items.length);
  mesh.name='Stone fortifications';mesh.castShadow=mesh.receiveShadow=true;
  items.forEach(([m,c],i)=>{mesh.setMatrixAt(i,m);mesh.setColorAt(i,c);});
  scene.add(mesh);
 }
 return cells.size;
}

