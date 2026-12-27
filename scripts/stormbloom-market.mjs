// Stormbloom market pilot. Front-left vertex, storeys and palette per lot.
import fs from 'node:fs';
import * as T from '../assets/vendor/three/three.module.min.js';
import {groundFloor} from '../js/house-ground.mjs';
import {pieces} from '../js/town-paving.mjs';
import {placeHomes,wallPixels} from '../js/house-mesh.mjs';
const lots=JSON.parse(fs.readFileSync(new URL('../native/godot/stormbloom.json',import.meta.url))).features.find(f=>f.id==='buildings').coordinates;
const out=[];
const selected=[[0,4,3,'terracotta'],[0,2,2,'teal'],[2,4,2,'cobalt'],[26,4,2,'terracotta'],[1,2,2,'slate'],[7,2,3,'terracotta'],[8,0,2,'teal'],[27,2,3,'slate']];
for(const [id,start,stories,palette] of selected){
 const p=lots[id][0].map(([x,y])=>new T.Vector2(x/2,-y/2));
 let [a,b,c,d]=[0,1,2,3].map(i=>p[(start+p.length-i)%p.length]);
 if(id===0){
  // Extend the re-entrant edge to the rear boundary to meet the return wing.
  const rear=p[5].clone().sub(p[0]),side=p[2].clone().sub(p[3]);
  const joint=p[0].clone().addScaledVector(rear,p[3].clone().sub(p[0]).cross(side)/rear.cross(side));
  if(start===4){c=joint;d=p[5];}
  else d=joint;
 }
 // The two five-sided plots each have a short chamfer on the back.
 if(id===2)[a,b,c,d]=[p[0],p[4],p[3],p[1]];
 if(id===26)[a,b,c,d]=[p[4],p[3],p[2],p[0]];
 const corners=[a,b,c,d];
 if(corners.some((pt,i)=>corners[(i+1)%4].clone().sub(pt).cross(corners[(i+2)%4].clone().sub(pt))>=0))throw Error('Folded footprint '+id);
 const width=Math.round(a.distanceTo(b)/3),depth=Math.round((a.distanceTo(d)+b.distanceTo(c))/6);
 const cuts=[[],[[-width*10,width*10,3]],[],[[-width*10,width*10,3]]];
 const home={x:0,z:0,width,depth,front:'s',stories,palette,cuts};
 const bays=[];
 for(let side=0;side<4;side++){
  const n=side%2?depth:width;
  for(let j=0;j<n;j++){
   const door=side===0&&j===Math.floor(n/2);
   bays.push({x:[j,width-.5,width-1-j,-.5][side],z:[depth-.5,depth-1-j,-.5,j][side],
    rotation:side*Math.PI/2,palette,kind:door?'door':side===0?'window':'wall',width:door?.44:.5,inside:side!==0,lip:side===0?.4:0});
  }
 }
 const scene=new T.Group();
 placeHomes(scene,[{homes:[home],bays,ground:groundFloor(bays),upper:groundFloor([{...home,kind:'upper'}])}],3,3.5);
 scene.updateMatrixWorld(true);
 const m=new T.Matrix4(),v=new T.Vector3(),color=new T.Color();
 scene.traverse(obj=>{
  if(!obj.isMesh)return;
  const {index,attributes:g}=obj.geometry;
  for(let k=0;k<(obj.isInstancedMesh?obj.count:1);k++){
   if(obj.isInstancedMesh){obj.getMatrixAt(k,m);m.premultiply(obj.matrixWorld)}else m.copy(obj.matrixWorld);
   for(let j=0;j<(index?.count??g.position.count);j++){
    const i=index?index.getX(j):j;
    v.fromBufferAttribute(g.position,i).applyMatrix4(m);
    color.copy(obj.material.color);
    if(obj.instanceColor)obj.getColorAt(k,color);
    if(g.color)color.fromBufferAttribute(g.color,i);
    if(obj.material.transparent)color.setHex(0x47616a);
    // Bilinear lot coordinates preserve all four wall lines and shared corners.
    const u=(v.x+1.5)/(width*3),t=(v.z+1.5)/(depth*3);
    let back=d.clone().lerp(c,u);
    if(id===2||id===26){
     const corner=p[id===2?2:1], split=d.distanceTo(corner)/(d.distanceTo(corner)+corner.distanceTo(c));
     back=u<split?d.clone().lerp(corner,u/split):corner.clone().lerp(c,(u-split)/(1-split));
    }
    const coord=key=>t*((1-u)*a[key]+u*b[key])+(1-t)*back[key];
    out.push(coord('x'),v.y,coord('y'),color.r,color.g,color.b,g.uv?.getX(i)??0,g.uv?.getY(i)??0,
     ({rock:1,plaster:2})[obj.userData.wallFinish]??0);
   }
  }
 });
}
if(!out.length||out.length%27||!out.every(Number.isFinite))throw Error('Invalid market mesh');
// Rasterise the original courtyard and brick courses into reusable ground maps.
function paving(code){
 const pixels=Buffer.alloc(512*512*4);
 for(let i=0;i<pixels.length;i+=4)pixels.writeUInt32BE(0x675e51ff,i);
 const map={ground:Array(6).fill(code.repeat(6))};
 for(let z=1;z<=4;z++)for(let x=1;x<=4;x++)pieces(map,x,z,(k,i,u,v,w,h,r,col)=>{
  const cx=(x+u-.5)*128,cy=(z+v-.5)*128,cs=Math.cos(r),sn=Math.sin(r);
  for(let y=Math.floor(cy)-13;y<=cy+13;y++)for(let j=Math.floor(cx)-13;j<=cx+13;j++){
   const dx=Math.abs((j-cx)*cs+(y-cy)*sn),dy=Math.abs((y-cy)*cs-(j-cx)*sn);
   const edge=Math.min(w*64-dx,h*64-dy,(w+h)*64-dx-dy-1.6);
   if(edge<0)continue;
   const offset=((y&511)*512+(j&511))*4;
   for(let c=0;c<3;c++)pixels[offset+c]=((col>>(16-8*c))&255)*(edge<1?.84:1);
  }
 });
 return pixels;
}
fs.writeFileSync(process.argv[2],Buffer.concat([Buffer.from(wallPixels('rock')),Buffer.from(wallPixels('plaster')),paving('k'),paving('b'),Buffer.from(new Float32Array(out).buffer)]));
console.log(JSON.stringify([...new Set(selected.map(x=>x[0]))]));

