import * as T from '../assets/vendor/three/three.module.min.js';
import props from './street-goods.mjs';
import goods from './market-goods.mjs';
import {shape} from './market-merchants.mjs';
import {streetSites} from './market-sites.mjs';

export function streetDetails(scene,map,market,cell,sun,lantern,renderer,reduced){
 if(!market)return;
 const group=new T.Group();scene.add(group);
 const cache=new Map(),fires=[],mat=new T.MeshStandardMaterial({vertexColors:true,roughness:.86,side:T.DoubleSide});
 function at(x,z,yaw=0){
  const g=new T.Group();g.position.set(x*cell,0,z*cell);g.rotation.y=yaw;group.add(g);return g;
 }
 function put(g,id,x,y,z,w,yaw=0){
  const item=id.startsWith('+')?goods[id.slice(1)]:props[id];
  if(!cache.has(id))cache.set(id,shape(item));
  const mesh=new T.Mesh(cache.get(id),mat);
  mesh.name=id;mesh.position.set(x,y,z);mesh.scale.setScalar(w).multiply(new T.Vector3(...item[2]));
  mesh.rotation.y=yaw;mesh.castShadow=mesh.receiveShadow=true;g.add(mesh);return mesh;
 }
 // Soft flame layers share one small procedural texture.
 const tile=document.createElement('canvas');tile.width=128;tile.height=192;
 const brush=tile.getContext('2d');
 const ramp=brush.createLinearGradient(0,0,0,192);
 for(const [stop,color] of [[0,'#ff421000'],[.24,'#ff5010a0'],[.56,'#ff9308ee'],[.79,'#ffe474'],[1,'#ffab2300']])ramp.addColorStop(stop,color);
 brush.fillStyle=ramp;brush.filter='blur(3px)';
 brush.beginPath();brush.moveTo(60,0);brush.bezierCurveTo(114,60,42,60,106,110);
 brush.bezierCurveTo(150,220,-20,220,23,115);brush.bezierCurveTo(42,76,77,65,60,0);brush.fill();
 const image=new T.CanvasTexture(tile);image.colorSpace=T.SRGBColorSpace;
 const sheet=new T.SpriteMaterial({map:image,depthWrite:false,blending:T.AdditiveBlending});
 function fire(g,x,y,z,r){
  const f=new T.Group();f.position.set(x,y,z);g.add(f);
  for(let i=0;i<5;i++){
   const m=new T.Sprite(sheet),a=i*Math.PI/2;
   m.position.set(i?r*.53*Math.sin(a):0,r*(i?.48:.8),i?r*.53*Math.cos(a):0);
   m.scale.set(r*(i?.9:1.35),r*(i?1.9:2.8),1);f.add(m);
  }
  fires.push({f,r,p:f.getWorldPosition(new T.Vector3()),phase:fires.length*1.83});
 }
 for(const [x,z,type] of streetSites(map)){
  const g=at(x,z);g.name=type;
  if(type==='Cart'){
   put(g,'A1',0,0,0,2.68);
   put(g,'+C3',.17,.59,-.24,.44);put(g,'+D5',.19,.59,.24,.4);
   put(g,'+B3',.81,.59,0,.58);
  }else if(type==='Wagon'){
   put(g,'A2',0,0,0,2.84);
   put(g,'+D6',.42,.78,0,.72);put(g,'+B1',.96,.79,0,.49);
  }else if(type==='Forge'){
   put(g,'D1',-.35,0,-.49,1.76);fire(g,-.35,1.29,-.49,.23);
   put(g,'D2',.6,0,.62,.66);put(g,'E1',.78,1.02,.62,.19).rotateZ(Math.PI/2);
   put(g,'D4',-.83,0,.81,.8);
  }else{
   put(g,'E4',0,0,-.92,2.15);
   put(g,'+A5',.32,0,.43,1.55);
   put(g,'E3',.48,.8,.49,.7,.34);
   const hammer=put(g,'E2',-.14,.865,.18,.19);hammer.rotation.x=Math.PI/2;
   put(g,'D3',-1,0,.48,.69);
  }
 }
 const inscriptions=new Map();
 const icons={Greengrocer:'🍎',Baker:'🥖',Butcher:'🍖',Fishmonger:'🐟',Vintner:'🍷',Potter:'🏺','General merchant':'⚖',Forge:'⚒'};
 function sign(g,trade,x,z){
  put(g,'A4',x,0,z,1.14);
  const board=put(g,'A3',x-.13,1.37,z,.85);
  // Project onto the actual planks, reversing U on the back for legible type.
  const geometry=board.geometry;
  if(!geometry.attributes.uv){
   const {position,normal}=geometry.attributes,uv=[];
   for(let i=0;i<position.count;i++){
    const facing=normal.getZ(i);
    uv.push(.5+Math.sign(facing)*position.getX(i),Math.abs(facing)>.5?position.getY(i):0);
   }
   geometry.setAttribute('uv',new T.Float32BufferAttribute(uv,2));
  }
  if(!inscriptions.has(trade)){
   const c=document.createElement('canvas');c.width=1024;c.height=864;
   const ctx=c.getContext('2d');ctx.textAlign='center';
   ctx.font='119px "Segoe UI Symbol","Segoe UI Emoji"';
   const glyph=ctx.measureText(icons[trade]);
   const up=glyph.actualBoundingBoxAscent,down=glyph.actualBoundingBoxDescent;
   ctx.save();ctx.translate(512,428);ctx.scale(1.25,92/(up+down||119));
   ctx.fillText(icons[trade],0,(up-down)/2);ctx.restore();
   ctx.font='bold 76px Georgia';ctx.fillText(trade,512,631,428);
   // Use only glyph coverage, including on systems with full-color emoji.
   ctx.globalCompositeOperation='source-in';ctx.fillStyle='#101010';ctx.fillRect(0,0,c.width,c.height);
   ctx.globalCompositeOperation='destination-over';ctx.fillStyle='#fff';ctx.fillRect(0,0,c.width,c.height);
   const tex=new T.CanvasTexture(c);tex.colorSpace=T.SRGBColorSpace;
   const finish=mat.clone();finish.map=tex;finish.bumpMap=tex;finish.bumpScale=.0016;finish.roughness=1;
   inscriptions.set(trade,finish);
  }
  board.material=inscriptions.get(trade);
  put(g,'B1',x+.52,2.48,z,.22);fire(g,x+.52,2.63,z,.075);
 }
 for(const {x,z,trade} of market.userData.merchants||[])sign(at(x,z,x<32?Math.PI/2:-Math.PI/2),trade,.36,1.3);
 if(streetSites(map).some(s=>s[2]==='Forge'))sign(at(34,26),'Forge',.8,-.82);
 for(const [key,type] of Object.entries(map.forts||{})){
  if(!type.startsWith('gate'))continue;
  const [x,z]=key.split(',').map(Number);
  const g=at(x,z,type==='gateEW'?0:Math.PI/2);
  for(const side of [-1,1])for(const face of [-1,1]){
   const w=face>0?1.1:1.32,id=face>0?'C2':'C3';
   put(g,id,side*2.37,0,face*2.4,w);
   fire(g,side*2.37,w*props[id][2][1]-.09,face*2.4,.36);
  }
 }
 for(const h of map.timberHomes||[]){
  const dir='senw'.indexOf(h.front);if(dir<0)continue;
  const length=dir%2?h.depth:h.width;
  const g=at(h.x+(h.width-1)/2,h.z+(h.depth-1)/2,dir*Math.PI/2);
  const front=(dir%2?h.width:h.depth)*cell/2-(h.setbackCm||0)/100;
  const x=-length*cell/2+.64;
  if((h.x+h.z)%2){
   put(g,'B2',x,1.88,front+.21,.5,Math.PI/2);
   fire(g,x,2.73,front+.36,.12);
  }else{
   put(g,'B1',x,2.02,front+.12,.31);
   fire(g,x,2.25,front+.21,.085);
  }
 }
 const lights=Array.from({length:5},(_,i)=>{
  const l=new T.PointLight(0xffa152,0,10,1.7);scene.add(l);
  l.castShadow=i<2;l.shadow.autoUpdate=false;l.shadow.mapSize.set(512,512);l.shadow.bias=-.001;l.shadow.normalBias=.028;
  return l;
 });
 const sky=scene.background,ambient=scene.children.find(o=>o.isHemisphereLight);
 const daylight=[sun.intensity,sun.color.clone(),ambient.intensity,ambient.color.clone(),scene.fog.color.clone(),lantern.intensity];
 let night=false,last='';
 function toggle(){
  night=!night;
  scene.background=night?new T.Color(0x101b32):sky;
  scene.fog.color.copy(night?new T.Color(0x152039):daylight[4]);
  sun.intensity=night?.48:daylight[0];sun.color.copy(night?new T.Color(0x9bbaff):daylight[1]);
  ambient.intensity=night?.48:daylight[2];ambient.color.copy(night?new T.Color(0x889ddd):daylight[3]);
  lantern.intensity=night?2:daylight[5];renderer.shadowMap.needsUpdate=true;
 }
 function update(now,camera){
  const t=reduced?0:now*.007;
  for(const a of fires){
   a.f.scale.y=1+.16*Math.sin(t+a.phase)+.08*Math.sin(t*2.3+a.phase);
   a.f.children.forEach((m,i)=>{m.scale.y=a.r*(i?1.9:2.8)*(1+.19*Math.sin(t*1.7+i*5+a.phase));m.position.x=a.r*((i?.53*Math.sin(i*Math.PI/2):0)+.09*Math.cos(t+i));});
   a.distance=a.p.distanceToSquared(camera.position);
  }
  fires.sort((a,b)=>a.distance-b.distance);
  const key=fires.slice(0,2).map(a=>a.phase).join(',');
  if(key!==last){last=key;for(const l of lights)if(l.castShadow)l.shadow.needsUpdate=true;renderer.shadowMap.needsUpdate=true}
  lights.forEach((l,i)=>{
   const a=fires[i];if(!a){l.intensity=0;return}
   l.position.copy(a.p);l.position.y+=a.r*1.4;
   l.intensity=(night?13:3)*(.45+a.r*2)*a.f.scale.y;
  });
 }
 return {toggle,update};
}

