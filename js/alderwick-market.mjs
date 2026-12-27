import {stalls} from './market-sites.mjs';
import {furnish} from './market-merchants.mjs';
import * as T from '../assets/vendor/three/three.module.min.js';
import props from './alderwick-props.mjs';

const dyes=[0xb33b30,0xe3aa38,0x35779d,0x508046,0xf3deb0];
function geometry(kind){
 const [,points,cloth,wood]=props[kind],pos=[],colors=[],uv=[];
 for(const indices of [cloth,wood])for(let i=0;i<indices.length;i+=3){
  const ids=indices.slice(i,i+3).map(j=>3*j);
  const [x,y,z]=[0,1,2].map(d=>ids.reduce((s,j)=>s+points[j+d],0)/3);
  const tint=indices===wood?0x69412a:kind===6?dyes[Math.floor((x+3)*4)%5]:
   kind>=4?[0x943c32,0x376b89][kind-4]:kind===0?0xa7392c:
   0xffffff;
  const color=new T.Color(tint);
  if(kind===4||kind===5)color.multiplyScalar(.9+.11*Math.sin(x*12+z*17+y));
  for(const j of ids){uv.push((kind===1?points[j]:points[j+2])*1.15,.5);pos.push(points[j],points[j+1],points[j+2]);colors.push(color.r,color.g,color.b)}
 }
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 g.setAttribute('color',new T.Float32BufferAttribute(colors,3));
 if(kind>=1&&kind<=3){
  g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));
  g.addGroup(0,cloth.length,0);g.addGroup(cloth.length,wood.length,1);
 }
 g.computeVertexNormals();g.computeBoundingBox();return g;
}

export function placeMarket(scene,map,cell){
 if(map.id!=='alderwick')return;
 const group=new T.Group();group.name='Alderwick market';scene.add(group);
 const shapes=props.map((_,i)=>geometry(i));
 const mat=new T.MeshStandardMaterial({vertexColors:true,roughness:.94,side:T.DoubleSide});
 const materials=shapes.map((_,i)=>{
  if(i<1||i>3)return mat;
  const dye=dyes[[0,2,0,1][i]];
  const tex=new T.DataTexture(new Uint8Array([dye>>16,(dye>>8)&255,dye&255,255,241,219,173,255]),2,1);
  tex.colorSpace=T.SRGBColorSpace;tex.wrapS=T.RepeatWrapping;tex.needsUpdate=true;
  const fabric=mat.clone();fabric.map=tex;
  return [fabric,mat];
 });
 function add(kind,x,z,angle){
  const mesh=new T.Mesh(shapes[kind],materials[kind]);mesh.name=props[kind][0];
  mesh.position.set(x*cell,0,z*cell);mesh.rotation.y=angle;
  mesh.castShadow=mesh.receiveShadow=true;group.add(mesh);return mesh;
 }
 let seed=4127;
 const rand=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296);
 // Trading islands flank the gate approaches. Keep the north/south aisle open.
 for(const [x,z,kind] of stalls(map)){
  add(kind,x,z,(kind===1?Math.PI/2:0)+(rand()-.5)*.28);
 }
 furnish(group,stalls(map),cell);
 // Find contiguous two- or three-square roads with opposing facades.
 const homes=map.timberHomes||[];
 for(const acrossX of [true,false]){
  const at=(a,b)=>acrossX?[a,b]:[b,a];
  const road=(a,b)=>{const [x,z]=at(a,b);return map.ground[z]?.[x]==='b'};
  const house=(a,b)=>{const [x,z]=at(a,b);return homes.find(h=>x>=h.x&&x<h.x+h.width&&z>=h.z&&z<h.z+h.depth)};
  const recent=[];
  for(let b=1;b<(acrossX?map.height:map.width)-1;b++)for(let a=1;a<(acrossX?map.width:map.height)-1;a++){
   if(!road(a,b)||road(a-1,b))continue;
   let end=a+1;while(road(end,b))end++;
   if(end-a<2||end-a>3)continue;
   const left=house(a-1,b),right=house(end,b);
   if(!left||!right||recent.some(([p,q])=>Math.abs(p-a)<4&&b-q<5)||rand()<.23)continue;
   const setback=(h,f)=>h.front===f?(h.setbackCm||0)/100:0;
   const lo=(a-.5)*cell-setback(left,acrossX?'e':'s');
   const hi=(end-.5)*cell+setback(right,acrossX?'w':'n');
   const [x,z]=at((lo+hi)/2/cell,b+.36);
   const flags=add(6,x,z,acrossX?0:-Math.PI/2);
   flags.scale.x=(hi-lo+.45)/4.83;
   flags.position.y=Math.min(left.stories,right.stories)>=2?3.45:2.12;
   recent.push([a,b]);
  }
 }
 return group;
}

