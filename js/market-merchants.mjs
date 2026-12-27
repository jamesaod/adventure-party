import * as T from '../assets/vendor/three/three.module.min.js';
import goods from './market-goods.mjs';

const trades={
 Greengrocer:['D1','D3','F2','G2','G5'],
 Baker:['D5','D6','F6','F5','F3'],
 Fishmonger:['B4','C3','H1','H1','H1'],
 Butcher:['C3','B1','H4','H6','H5'],
 Potter:['I1','I2','I3','I4','I5'],
 Vintner:['B1','B3','J1','J2','J3','J4','J5'],
 'General merchant':['C4','C5','J6','I6','D1','I3']
};
export function shape([points,faces]){
 const p=[],colors=[],c=new T.Color();
 for(let i=0;i<faces.length;i+=4){
  c.setHex(faces[i+3]);
  for(let k=0;k<3;k++){
   const j=faces[i+k]*3;p.push(points[j],points[j+1],points[j+2]);colors.push(c.r,c.g,c.b);
  }
 }
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(p,3));
 g.setAttribute('color',new T.Float32BufferAttribute(colors,3));
 g.computeVertexNormals();return g;
}
export function furnish(group,sites,cell){
 let seed=675;
 const random=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296);
 const deck=[],batches=new Map();
 const material=new T.MeshStandardMaterial({vertexColors:true,roughness:.88,side:T.DoubleSide});
 for(const [x,z,kind] of sites){
  if(!deck.length)deck.push(...Object.keys(trades));
  const trade=deck.splice(Math.floor(random()*deck.length),1)[0];
  const [left,right,...wares]=trades[trade];
  const base=new T.Matrix4().makeRotationY(x<32?Math.PI/2:-Math.PI/2).setPosition(x*cell,0,z*cell);
  const small=kind===3;
  function put(id,a,b,h,w,angle=0,height=w*goods[id][2][1]){
   const matrix=new T.Matrix4().makeRotationY(angle).scale(new T.Vector3(w,height,w*goods[id][2][2])).setPosition(a,h,b);
   if(!batches.has(id))batches.set(id,[]);
   batches.get(id).push(matrix.premultiply(base));
  }
  const tw=small?1.45:1.94, top=.86;
  put(small?'A5':'A3',0,.32,0,tw,0,top);
  const rear=trade==="Fishmonger"?-.46:-.61;
  put(left,-.55,rear,0,.58,-.09);
  put(right,.53,rear,0,.64,.12);
  if(trade==='Fishmonger')put('H2',0,-1.12,0,1.42,0,1.47);
  const offset=Math.floor(random()*wares.length);
  for(let i=0;i<4;i++)for(let j=0;j<2;j++){
   const a=(i-1.5)*tw*.226,b=.32+(j-.5)*.38;
   const id=wares[(i+j+offset)%wares.length];
   const w=(id.startsWith('J')?.14:id==='I6'?.18:small?.285:.34)*(.91+.09*random());
   put(id,a,b,top-.006,w,(random()-.5)*.33);
   if(id==='G2'||id==='F2'||id==='F6'||id==='H1')put(id,a,b,top+w*goods[id][2][1]*.78,w*.82,.29);
  }
  if(trade==='Greengrocer'){
   for(const a of [-.11,.1])for(const b of [-.1,.1])put('F1',.53+a,-.61+b,.26,.19);
  }
  if(trade==='Baker')put('F4',0,.32,top,.15);
  group.userData.merchants??=[];group.userData.merchants.push({x,z,trade});
 }
 for(const [id,list] of batches){
  const mesh=new T.InstancedMesh(shape(goods[id]),material,list.length);
  mesh.name='Market '+id;mesh.castShadow=mesh.receiveShadow=true;
  list.forEach((m,i)=>mesh.setMatrixAt(i,m));group.add(mesh);
 }
}

