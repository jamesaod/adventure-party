import * as T from '../assets/vendor/three/three.module.min.js';
import {homeLayout} from './home-layout.mjs';
import furniture from './home-goods.mjs';
import goods from './market-goods.mjs';
import {shape} from './market-merchants.mjs';

export function furnishHomes(scene,map,cell,height){
 const {rooms}=homeLayout(map);
 if(!rooms.length)return;
 const material=new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.9});
 const batches=new Map(),lights=[];
 const glowing=new T.MeshBasicMaterial({color:0xffbd4c});
 const flame=new T.SphereGeometry(.045,6,6);
 function light(base,x,y,z,power){
  const pos=new T.Vector3(x,y,z).applyMatrix4(base);
  lights.push({pos,power});
  const mesh=new T.Mesh(flame,glowing);mesh.position.copy(pos);mesh.scale.y=2;scene.add(mesh);
 }
 for(const {h,items,type,fit} of rooms){
  const minX=(fit.sx*(h.x-.5)+fit.tx)*cell,minZ=(fit.sz*(h.z-.5)+fit.tz)*cell;
  const maxX=minX+fit.sx*h.width*cell,maxZ=minZ+fit.sz*h.depth*cell;
  for(const {x,z,side,use} of items){
   // Centre each group in the remaining footprint after the street setback.
   const w=Math.min(maxX,(x+.5)*cell)-Math.max(minX,(x-.5)*cell);
   const d=Math.min(maxZ,(z+.5)*cell)-Math.max(minZ,(z-.5)*cell);
   const cx=Math.max(minX,(x-.5)*cell)+w/2,cz=Math.max(minZ,(z-.5)*cell)+d/2;
   const rot='nwse'.indexOf(side)*Math.PI/2;
   const scale=Math.min(1,w/3,d/3);
   const base=new T.Matrix4().makeRotationY(rot).scale(new T.Vector3(scale,1,scale)).setPosition(cx,0,cz);
   function put(id,a,y,b,width,yaw=0){
    const data=furniture[id]||goods[id];
    const [,sy,sz]=data[2];
    if(!batches.has(id))batches.set(id,{geometry:shape(data),list:[]});
    const matrix=new T.Matrix4().makeRotationY(yaw).scale(new T.Vector3(width,width*sy,width*sz)).setPosition(a,y,b);
    batches.get(id).list.push(matrix.premultiply(base));return y+width*sy;
   }
   const rich=['Merchant','Great hall','Inn'].includes(type);
   if(use==='bed'||use==='lowBed'){
    const tall=use==='bed'&&rich;
    const name=tall?'Bed_01':'Bed_02',s=.81;
    put(name,0,0,-.34,(tall?2.837:2.669)*s);
    put(name+'_Insert_01',(tall?.145:.067)*s,(tall?.143:.228)*s,-.332,(tall?2.894:2.588)*s);
    put('Pelt_04',0,.01,.85,1.12);
   }else if(use==='dining'){
    const small=type==='Cottage';
    const top=put(small?'Table_Small_02':'Table_02',0,0,0,small?1.23:2.31);
    for(const dir of [-1,1]){
     if(small||rich)put(small?'Stool_01':'Chair_01',0,0,dir*.94,small?.52:.63,dir===1?Math.PI:0);
     else put('Bench_01',0,0,dir*.96,1.82);
     const a=dir*(small?.33:.68);
     put('Plate_01',a,top,.09,.34);
     put(dir===1?'F6':'F3',a,top+.023,.09,.24);
     put('I6',a,top,-.22,.15);
    }
    if(!small){put('J4',-.33,top,-.21,.14);put('I5',.31,top,.12,.25)}
    if(rich&&use==='dining')put('Chandelier_01',0,height-1.14,0,1.2);
    const candle=put('Candle_01',0,top,-.11,.16);
    light(base,0,candle+.042,-.11,5);
   }else if(use==='hearth'){
    put('Fire_Pit_01',-.25,0,-.48,1.1);
    put('Cauldron_01',-.25,.52,-.48,.55);
    put('I1',.83,0,-.71,.53);put('D1',.77,0,.05,.54);
    for(const dx of [-.22,0,.22])light(base,dx-.25,.54,-.19,10);
   }else if(use==='storage'||use==='rack'){
    put(use==='rack'?'Weapon_Rack_01':'Shelf_01',0,0,-.9,1.9);
    put('Chest_01',-.4,0,.13,1.24);put('B3',.76,0,.12,.65);
   }else if(use==='supplies'){
    put('C4',-.61,0,-.6,1.1);put('B1',.55,0,-.76,.81);
    put('D6',.18,0,.37,1.28);
   }else if(use==='throne'){
    put('Throne_01',0,0,-.65,1.03,0);
    put('Pelt_04',0,.01,.68,1.35);
    for(const a of [-.92,.92])light(base,a,put('Candelabra_01',a,0,-.78,.63)+.04,-.78,6);
   }
  }
 }
 for(const [name,{geometry,list}] of batches){
  const mesh=new T.InstancedMesh(geometry,material,list.length);
  mesh.name='Interior '+name;mesh.castShadow=mesh.receiveShadow=true;
  list.forEach((m,i)=>mesh.setMatrixAt(i,m));scene.add(mesh);
 }
 const lamp=new T.PointLight(0xffb665,0,5,1.6);scene.add(lamp);
 return camera=>{
  const p=camera.position;
  const room=rooms.find(({h})=>p.x/cell>=h.x-.5&&p.x/cell<h.x+h.width-.5&&p.z/cell>=h.z-.5&&p.z/cell<h.z+h.depth-.5);
  lamp.intensity=0;if(!room)return;
  let best=36;
  for(const {pos,power} of lights){
   const dist=p.distanceToSquared(pos);
   if(dist<best&&Math.abs(pos.x/cell-room.h.x-(room.h.width-1)/2)<room.h.width/2&&Math.abs(pos.z/cell-room.h.z-(room.h.depth-1)/2)<room.h.depth/2){
    lamp.position.copy(pos);lamp.position.y+=.18;lamp.intensity=power;best=dist;
   }
  }
 };
}

