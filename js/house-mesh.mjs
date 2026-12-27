import stones from './ircss-stones.mjs';
import {generate as requestPlan} from './house-channel.mjs';
import {groundFloor} from './house-ground.mjs';
import * as T from '../assets/vendor/three/three.module.min.js';
import {explorationDoorWidth} from './exploration-materials.mjs?v=R238C274';
import {edgeKey,houseInsets} from './exploration-edges.mjs?v=R238C278';
function roofFacing({front,ridge}){
 if(ridge==='ns')return 's';
 if(ridge==='ew')return 'e';
 return front;
}
export function homeGroups(map){
 const groups=new Map(),edges=new Set(map.edges?.map(edgeKey)),used=new Set();
 for(const h of Array.isArray(map.timberHomes)?map.timberHomes:[]){
  if(!h)continue;
  const {x,z,width:w,depth:d,front}=h;
  if(![x,z,w,d].every(Number.isInteger)||x<0||z<0||w<2||d<2||x+w>map.width||z+d>map.height||!['s','w','n','e'].includes(front))continue;
  // Opening a perimeter or removing the floor takes down the upper structure.
  let ok=true;
  for(let u=x;u<x+w;u++)if(!edges.has('h:'+u+','+z)||!edges.has('h:'+u+','+(z+d)))ok=false;
  for(let v=z;v<z+d;v++)if(!edges.has('v:'+x+','+v)||!edges.has('v:'+(x+w)+','+v)||map.grid[v].slice(x,x+w).includes('#'))ok=false;
  if(!ok||used.has(x+','+z))continue;
  used.add(x+','+z);
  const side=['w','e'].includes(roofFacing(h)),a=side?d:w,b=side?w:d;
  const id=a+'x'+b;
  if(!groups.has(id))groups.set(id,[]);
  groups.get(id).push(h);
 }
 return groups;
}

// Face order follows the quarter turns used for the facade matrices.
function contacts(h,all){
 const {x,z,width:w,depth:d}=h,cuts=[[],[],[],[]];
 for(const b of all){
  if(h===b)continue;
  const stories=b.stories??3;
  const dx=[Math.max(x,b.x),Math.min(x+w,b.x+b.width)].map(v=>2*(v-x)-w);
  const dz=[Math.max(z,b.z),Math.min(z+d,b.z+b.depth)].map(v=>2*(v-z)-d);
  if(dx[0]<dx[1]){
   dx[0]=2*(b.x-x)-w;dx[1]=dx[0]+2*b.width;
   if(z+d===b.z)cuts[0].push([...dx,stories]);
   if(z===b.z+b.depth)cuts[2].push([...[-dx[1],-dx[0]],stories]);
  }
  if(dz[0]<dz[1]){
   dz[0]=2*(b.z-z)-d;dz[1]=dz[0]+2*b.depth;
   if(x+w===b.x)cuts[1].push([...[-dz[1],-dz[0]],stories]);
   if(x===b.x+b.width)cuts[3].push([...dz,stories]);
  }
 }
 return cuts;
}
import bricks from './house-bricks.mjs';
const masonryHome=h=>h.walls==='cathedral'||h.walls==='stone'||h.walls==='brick';
// Pack the Bricks profiles in alternating courses against a continuous mortar core.
const mortar=0x805443;
function brickCourses(){
 const groups=bricks.map(()=>[]);
 function row(frame,left,right,low,high,z,index){
  const pitch=.375;
  for(let x=Math.floor(left/pitch)*pitch-(index&1)*pitch/2;x<right;x+=pitch){
   const a=Math.max(left,x),b=Math.min(right,x+pitch);
   if(b-a<.018||high-low<.012)continue;
   const m=new T.Matrix4().makeTranslation((a+b)/2,(low+high)/2,z).premultiply(frame);
   const v=m.elements;
   const seed=(Math.imul(Math.round(v[12]*100),73856093)^Math.imul(Math.round(v[13]*100),19349663)^Math.imul(Math.round(v[14]*100),83492791))>>>0;
   m.scale(new T.Vector3(b-a-.004,high-low-.003,.052+(seed%9)*.001));
   // Preserve the seeded layout. Replace only the wedge (Bricks.089).
   const profile=seed%bricks.length;
   groups[profile===11?4:profile].push([m,[0xac5036,0x95432e,0xb95e41,0xa44e35,0xb25338][(seed>>>9)%5]]);
  }
 }
 // Collect solid intervals in facade coordinates before placing any bricks.
 // A jamb splits a course only at heights where the opening actually exists.
 const runs=new Map();
 function panel(frame,[,x,y,z,w,h,d],bay){
  const scale=frame.elements[5],base=frame.elements[13];
  const count=Math.round(3.5*scale/.15),step=3.5/count;
  const phase=bay.phase??0;
  for(let i=Math.floor((y-h/2)/step);i*step<y+h/2;i++){
   const low=Math.max(y-h/2,i*step),high=Math.min(y+h/2,(i+1)*step);
   if(high-low<1e-6)continue;
   const key=[bay.facade,base,low.toFixed(6),high.toFixed(6),z+d/2].join(':');
   if(!runs.has(key))runs.set(key,{
    frame:frame.clone().multiply(new T.Matrix4().makeTranslation(-bay.u,0,0)),
    low,high,depth:z+d/2,index:phase+i,spans:[]
   });
   runs.get(key).spans.push([bay.u+x-w/2,bay.u+x+w/2]);
  }
 }
 function emit(parent){
  for(const {frame,low,high,depth,index,spans} of runs.values()){
   spans.sort((a,b)=>a[0]-b[0]);
   let [left,right]=spans[0];
   for(let i=1;i<spans.length;i++){
    const [a,b]=spans[i];
    if(a>right+1e-6){
     row(frame,left,right,low,high,depth,index);
     left=a;
    }
    right=Math.max(right,b);
   }
   row(frame,left,right,low,high,depth,index);
  }
  groups.forEach((items,i)=>{
   if(!items.length)return;
   const [pts,indices]=bricks[i],g=new T.BufferGeometry();
   // Keep the chipped faces but broaden the ends to close the original scatter gaps.
   const p=pts.map((v,k)=>k%3===2?v:Math.sign(v)*.5*Math.pow(2*Math.abs(v),.32));
   g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setIndex(indices);
   const geo=g.toNonIndexed();geo.computeVertexNormals();
   const mesh=new T.InstancedMesh(geo,new T.MeshLambertMaterial({side:T.DoubleSide}),items.length);
   items.forEach(([m,c],j)=>{mesh.setMatrixAt(j,m);mesh.setColorAt(j,new T.Color(c))});
   mesh.name='GenerateHouse brick course';mesh.receiveShadow=true;parent.add(mesh);
  });
 }
 return {row,panel,emit};
}
export async function loadHomes(map){
 const edges=new Map(map.edges?.map(e=>[edgeKey(e),e]));
 const grouped=[...homeGroups(map).values()],all=grouped.flat(),seen=new Set();
 // Run the identical generator locally for towns, avoiding dozens of
 // sequential host round trips and large JSON payloads.
 const generate=all.length>=16?groundFloor:requestPlan;
 const {offsets,segments}=houseInsets(all);
 // When a neighbour steps back, the front end of the shared upper wall
 // becomes exterior. Keep that short return solid and free of openings.
 function returns(h){
  const result=[];
  if(!masonryHome(h))return result;
  const vertical=h.front==='n'||h.front==='s';
  const front=b=>vertical?b.z+(h.front==='s'?b.depth:0):b.x+(h.front==='e'?b.width:0);
  const start=b=>vertical?b.x:b.z,end=b=>start(b)+(vertical?b.width:b.depth);
  const depth=b=>vertical?(1-offsets.get(b).sz)*b.depth:(1-offsets.get(b).sx)*b.width;
  for(const b of all){
   if(h.front!==b.front||front(h)!==front(b)||depth(b)<=depth(h)+1e-6)continue;
   if(end(h)!==start(b)&&start(h)!==end(b))continue;
   const line=front(h)-.5+('se'.includes(h.front)?-1:1)*(depth(b)+depth(h))/2;
   const edge=Math.max(start(h),start(b))-.5;
   result.push({x:vertical?edge:line,z:vertical?line:edge,vertical,length:depth(b)-depth(h),stories:b.stories??3});
  }
  return result;
 }
 return Promise.all(grouped.map(async originals=>{
  const homes=originals.map(h=>({...h,
   alderwickGothic:map.id==='alderwick'&&h.walls==='cathedral'&&h.width===8&&h.depth===10&&h.front==='s'&&h.stories===2&&h.x===27&&h.z===11,
   stoneShade:stoneShade(h),returns:returns(h),inset:offsets.get(h),cuts:contacts(h,all)}));
  let owner;
  const bays=[];
  function add(axis,x,z,rotation,inside=false){
   const e=edges.get(edgeKey({axis,x,z}));
   if(!e||e.material!=='timber-frame'||Object.values(e.faceMaterials||{}).some(v=>v!=='timber-frame'))return;
   if(seen.has(e.id))return;
   seen.add(e.id);
   const side=rotation===0?0:rotation===Math.PI?2:rotation<0?3:1;
   const u=[2*(x-owner.x)+1-owner.width,owner.depth-1-2*(z-owner.z),owner.width-1-2*(x-owner.x),2*(z-owner.z)+1-owner.depth][side];
   inside ||= owner.cuts[side].some(([a,b])=>u>a&&u<b);
   const width=e.kind==='door'?explorationDoorWidth(e):e.width;
   bays.push({stoneShade:owner.stoneShade,inset:segments.get(edgeKey(e))??owner.inset,facade:[owner.x,owner.z,side].join(','),u:1.5*u,cathedral:owner.walls==='cathedral',oak:owner.walls==='oak',brick:owner.walls==='brick',lip:masonryHome(owner)?0:sideLip(owner.cuts[side]),palette:owner.palette,id:e.id,kind:e.kind,width,x:x-(axis==='v'?.5:0),z:z-(axis==='h'?.5:0),rotation,inside,hinge:e.hinge,open:e.initialOpen});
  }
  for(owner of homes){
   const {x,z,width,depth}=owner;
   for(let u=x;u<x+width;u++)for(let v=z;v<=z+depth;v++)
    add('h',u,v,v===z?Math.PI:0,v!==z&&v!==z+depth);
   for(let v=z;v<z+depth;v++)for(let u=x;u<=x+width;u++)
    add('v',u,v,u===x?-Math.PI/2:Math.PI/2,u!==x&&u!==x+width);
  }
  const ground=[];
  for(let i=0;i<bays.length;i+=32)ground.push(...await generate(bays.slice(i,i+32)));
  const upper=[];
  for(const h of homes)upper.push(...await generate([{kind:'upper',cathedral:h.walls==='cathedral',oak:h.walls==='oak',roofType:h.roofType,brick:h.walls==='brick',stone:masonryHome(h),stories:h.stories??3,width:h.width,depth:h.depth,front:roofFacing(h),cuts:h.cuts,x:h.x,z:h.z}]));
  // Repeat foundation bays vertically, keeping the original roof elevations.
  const masonry=[];
  homes.forEach((home,i)=>{
   if(!masonryHome(home))return;
   const {x,z,width,depth,palette,cuts}=home,{levels}=upper[i];
   for(let level=1;level<levels.length;level++)for(let side=0;side<4;side++){
    const count=side%2?depth:width;
    for(let j=0;j<count;j++){
     const u=2*j+1-count;
     if(cuts[side].some(([a,b,n])=>a<u&&u<b&&n>level))continue;
     const cx=[x+j,x+width-.5,x+width-1-j,x-.5][side];
     const cz=[z+depth-.5,z+depth-1-j,z-.5,z+j][side];
     // Keep masonry alongside a neighboring roof, without cutting an opening.
     const besideRoof=cuts[side].some(([a,b,n])=>a<u&&u<b&&n===level);
     const window=!besideRoof&&(home.walls==='cathedral'||(count<3?j===level%2:(j+level+side)%3!==0));
     masonry.push({stoneShade:home.stoneShade,inset:home.inset,facade:[x,z,side].join(','),u:1.5*u,x:cx,z:cz,rotation:side*Math.PI/2,palette,
      phase:levels.slice(0,level).reduce((n,v,k)=>n+Math.round((v-(levels[k-1]||0))*3.5/2.353889/.15),0),bottom:levels[level-1],rise:levels[level]-levels[level-1],
      brick:home.walls==='brick',request:{cathedral:home.walls==='cathedral',brick:home.walls==='brick',kind:window?'window':'wall',width:.4,lip:0,x:cx+level*137,z:cz}});
    }
   }
  });
  for(let i=0;i<masonry.length;i+=32){
   const batch=masonry.slice(i,i+32),plans=await generate(batch.map(b=>b.request));
   batch.forEach((b,j)=>b.plan=plans[j]);
  }
  return {homes,bays,ground,upper,masonry};
 }));
}

export function houseBacking(groups){
 const ids=new Set();
 for(const group of groups)for(const {id} of group.bays)
  for(const key of [id,'edge-'+id,'edge-'+id+'-jamb-a','edge-'+id+'-jamb-b'])ids.add(key);
 return ids;
}

const tones=[0xd7bf9f,0x693d26,0x835134,0x714026,0x432818,0x6aabbc,0x415f25,0x74923f,0x988778,0x9f9087,0x958983,0xf3d6a3,0x568095,0x934631,0x883b29,0xa04e36];
const palettes={
 terracotta:[0xa14e35,0xf0cf92,0x55312b,0xb9a084],
 slate:[0x8099b1,0xf2e8d9,0x4c3027,0xc6b39c],
 teal:[0x49797a,0xe3bc82,0x88462c,0xac9c81],
 cobalt:[0x426da1,0xeacb94,0xa3402a,0xb9a891]
};
// Base, weathered and lighter tiles use the existing procedural tile assignments.
const roofColors={
 slateBlue:[0x526d88,0x435970,0x607d98],
 green:[0x788c71,0x797960,0x91a186],
 charcoal:[0x565458,0x414146,0x6b6665],
 clay:[0x88544e,0x714444,0x996763]
};
const oak=[0x35271e,0x684e3a,0x624b3b,0x594333,0x715b47];
// Stable per lot, independent of generation order. Offsets are in sRGB bytes.
const stoneShifts=[[8,3,-3],[-12,-7,-2],[4,7,11],[-4,-8,-11],[9,9,7],[1,-3,2],[-12,-5,5]];
function stoneShade(h){
 if(['oak','brick','cathedral'].includes(h.walls))return;
 let seed=Math.imul(h.x+1,73856093)^Math.imul(h.z+1,19349663);
 seed=Math.imul(seed^(seed>>>16),0x85ebca6b);
 const shift=stoneShifts[(seed>>>0)%stoneShifts.length];
 const rgb=(Object.hasOwn(palettes,h.palette)?palettes[h.palette]:palettes.terracotta)[3];
 return rgb+shift[0]*65536+shift[1]*256+shift[2];
}
function paint(name,tone,roofColor,stoneShade){

 if(tone>=17)return new T.Color(oak[tone-17]);
 if(tone>=13&&tone<=15&&Object.hasOwn(roofColors,roofColor))return new T.Color(roofColors[roofColor][tone-13]);
 const [roof,plaster,timber,originalStone]=Object.hasOwn(palettes,name)?palettes[name]:palettes.terracotta;
 const stone=stoneShade??originalStone;
 const base=[stone,timber,timber,timber,timber,null,null,null,stone,stone,stone,plaster,null,roof,roof,roof];
 return new T.Color(base[tone]??tones[tone]).multiplyScalar([.94,1.2,1.35,1.1,1,1,1,1,.86,1,.93,1,1,1,.86,1.12][tone]);
}
// A continuous straight fascia stops at the lot line, including partial joins.
function sideLip(cut){return cut.length?0:.25/Math.sqrt(3);}
function envelope({cuts,width,depth}){
 const [s,e,n,w]=cuts.map(sideLip);
 return {x:(e-w)/2,z:(s-n)/2,w:2*width+e+w,d:2*depth+s+n};
}
function primitive(key){
 if(key==='box')return new T.BoxGeometry();
 if(key[0]==='s'){
  const [points,index]=stones[Number(key.slice(1))],g=new T.BufferGeometry();
  g.setAttribute('position',new T.Float32BufferAttribute(points,3));g.setIndex(index);
  const flat=g.toNonIndexed();flat.computeVertexNormals();return flat;
 }
 const [axis,sides]=key.split(':');
 const g=new T.CylinderGeometry(.5,.5,1,Number(sides),1,false,Math.PI/2);
 if(axis==='x')g.rotateZ(Math.PI/2);
 return g;
}
function partMatrix([mat,x,y,z,w,h,d,profile,angle=0,roll=0]){
 const horizontal=w>h;
 return [profile?(horizontal?'x:':'y:')+profile:'box',mat,new T.Matrix4().makeRotationZ(roll).multiply(new T.Matrix4().makeRotationX(angle)).scale(new T.Vector3(w,h,d)).setPosition(x,y,z)];
}
// Periodic lime wash and fractured rock. Shared canvas maps also travel with combat draws.
const finishes=new Map();
export function wallPixels(kind){
 const N=512,stone=kind==="rock",data=new Uint8ClampedArray(N*N*4);
 let seed=stone?737:901;
 function random(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;}
 const field=new Float32Array(N*N);
 for(let n=4;n<=256;n*=2){
  const lattice=Float32Array.from({length:n*n},()=>random()*2-1);
  const at=(x,y)=>lattice[(y%n)*n+x%n];
  for(let y=0;y<N;y++)for(let x=0;x<N;x++){
   const u=x*n/N,v=y*n/N,i=Math.floor(u),j=Math.floor(v),a=u-i,b=v-j;
   const h=(1-b)*((1-a)*at(i,j)+a*at(i+1,j))+b*((1-a)*at(i,j+1)+a*at(i+1,j+1));
   field[y*N+x]+=stone?18*h-27*Math.max(0,1-10*Math.abs(h)):10*h;
  }
 }
 for(let i=0;i<field.length;i++){
  const gray=(stone?224:235)+field[i]+(random()-.5)*(stone?42:26)-(random()<.026?54:0);
  data.set([gray,gray,gray,255],4*i);
 }
 return data;
}
function wallMap(kind){
 if(typeof document==='undefined')return null;
 if(finishes.has(kind))return finishes.get(kind);
 const stone=kind==='rock',N=512,canvas=document.createElement('canvas');
 canvas.width=canvas.height=N;
 const ctx=canvas.getContext('2d'),img=ctx.createImageData(N,N);
 img.data.set(wallPixels(kind));
 ctx.putImageData(img,0,0);
 const map=new T.CanvasTexture(canvas);
 map.wrapS=map.wrapT=T.RepeatWrapping;map.colorSpace=T.SRGBColorSpace;
 finishes.set(kind,map);return map;
}
// Periodic oak grain. A single height field drives latewood lines, pores and sheen.
// Rows run along local U. Only the diffuse texture is encoded in sRGB.
function oakMaps(){
 if(finishes.has('oak'))return finishes.get('oak');
 const N=512,H=new Float32Array(N*N),tau=Math.PI*2;
 const diffuse=new Uint8ClampedArray(N*N*4),normal=new Uint8ClampedArray(diffuse.length),rough=new Uint8ClampedArray(diffuse.length);
 let seed=1723;
 const random=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296);
 const fibers=Float32Array.from({length:N*32},random);
 for(let x=0;x<N;x++){
  const u=x/N,a=u*tau;
  for(let y=0;y<N;y++){
   const v=y/N,i=y*N+x;
   const t=v+.007*Math.sin(a+tau*v*2)+.002*Math.cos(3*a+tau*v*5);
   const row=Math.floor(t*N)&511,j=x>>4,f=(x%16)/16;
   const fiber=(1-f)*fibers[row*32+j]+f*fibers[row*32+((j+1)%32)]-.5;
   const band=Math.cos(t*tau*43+.7*Math.sin(t*tau*13));
   const groove=Math.max(0,band)**6;
   H[i]=.24*fiber-.14*groove+.035*(random()-.5);
   const gray=239+82*fiber-30*groove+16*(random()-.5);
   diffuse.set([gray,gray,gray,255],4*i);
   const r=203+27*groove+34*fiber;
   rough.set([r,r,r,255],4*i);
  }
 }
 for(let i=0;i<H.length;i++){
  const x=i%N,y=i-x;
  const dx=H[y+((x-1)&511)]-H[y+((x+1)&511)],dy=H[(i-N)&(H.length-1)]-H[(i+N)&(H.length-1)];
  const scale=127/Math.hypot(dx,dy,1);
  normal.set([128+dx*scale,128+dy*scale,128+scale,255],4*i);
 }
 function texture(bytes){
  const t=new T.DataTexture(new Uint8Array(bytes.buffer),N,N);
  t.wrapS=t.wrapT=T.RepeatWrapping;
  t.generateMipmaps=true;t.minFilter=T.LinearMipmapLinearFilter;t.magFilter=T.LinearFilter;
  t.anisotropy=4;t.needsUpdate=true;return t;
 }
 const maps={map:texture(diffuse),normalMap:texture(normal),roughnessMap:texture(rough)};
 maps.map.colorSpace=T.SRGBColorSpace;
 finishes.set('oak',maps);return maps;
}
function oakMaterial(vertexColors=false){
 return new T.MeshStandardMaterial({...oakMaps(),metalness:0,roughness:1,vertexColors,side:T.DoubleSide});
}
function oakUV(g,w,h,phase){
 const uv=g.attributes.uv;
 for(let i=0;i<uv.count;i++){
  const u=uv.getX(i)*w,v=uv.getY(i)*h;
  uv.setXY(i,(w>=h?u:v)/2.4+phase*.371,(w>=h?v:-u)/1.35+phase*.217);
 }
}
function wallUV(g,w,h){
 const p=g.attributes.position,uv=[];
 for(let i=0;i<p.count;i++)uv.push((p.getX(i)+.37*p.getZ(i))*w,p.getY(i)*h);
 g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));
}
function fitLot(fit,cell){
 const m=new T.Matrix4();
 if(fit)m.makeScale(fit.sx,1,fit.sz).setPosition(fit.tx*cell,0,fit.tz*cell);
 return m;
}
function placeFacades(scene,groups,cell,doors,opened,cut,height){
 const batches=new Map(),courses=brickCourses();
 function push(key,tone,matrix,palette,isBrick=false,wood=tone>=17,shade){
  const finish=wood?'oak':isBrick?'brick':tone===11?'plaster':tone===0||key.startsWith('s')?'rock':'';
  const size=new T.Vector3().setFromMatrixScale(matrix);
  const w=key.startsWith('s')?1:size.x/2,h=key.startsWith('s')?1:size.y/2;
  const k=finish?[key,finish,wood?tone:0,w.toFixed(3),h.toFixed(3)].join(':'):key+(tone===5?'glass':'');
  if(!batches.has(k))batches.set(k,{key,finish,w,h,items:[]});
  batches.get(k).items.push([tone,matrix,palette,shade]);
 }
 // Recessed backing closes board joints, including around the original openings.
 function boards(frame,x,y,z,w,h,d,palette,step){
  const solid=(tone,u,v,a,b,c)=>push('box',tone,frame.clone().multiply(new T.Matrix4().makeScale(a,b,c).setPosition(u,v,z)),palette);
  solid(17,x,y,w,h,d);
  const bottom=y-h/2,top=y+h/2;
  for(let k=Math.floor(bottom/step);k*step<top;k++){
   const lo=Math.max(bottom,k*step),hi=Math.min(top,(k+1)*step);
   if(hi-lo>.007)solid(18+(Math.imul(k+Math.round(frame.elements[12]+frame.elements[14]),0x9e3779b1)>>>30),x,(lo+hi)/2,w,hi-lo-.006,d+.018);
  }
 }
 for(const {bays,ground,masonry=[]} of groups)bays.concat(cut?[]:masonry).forEach((b,i)=>{
  const frame=new T.Matrix4().makeRotationY(b.rotation).setPosition(b.x*cell,0,b.z*cell);
  frame.premultiply(fitLot(b.inset,cell));
  const plan=b.plan??ground[i];
  if(b.plan){
   const scale=height/2.353889;
   frame.elements[13]=b.bottom*scale;
   frame.scale(new T.Vector3(1,b.rise*scale/3.5,1));
  }
  if(b.oak&&!b.inside){
   for(const x of [-1.44,1.44])push('box',17,frame.clone().multiply(new T.Matrix4().makeScale(.12,3.5,.245).setPosition(x,1.75,0)),b.palette);
   for(const y of b.kind==='door'?[3.42]:[.08,3.42])push('box',17,frame.clone().multiply(new T.Matrix4().makeScale(3,.16,.23).setPosition(0,y,0)),b.palette);
  }
  for(const part of plan.parts){
   if(b.oak&&part[0]===0){boards(frame,...part.slice(1,7),b.palette,.25);continue}
   if(cut&&part[7]===7)continue;
   const [key,tone,m]=partMatrix(part);push(key,tone,m.premultiply(frame),b.palette,b.brick&&tone===0,tone>=17,b.stoneShade);
   if(b.brick&&tone===0&&!b.inside)courses.panel(frame,part,b);
  }
  for(const [shape,x,y,z,size] of plan.stones){
   const m=new T.Matrix4().makeScale(size,size,size).setPosition(x,y,z);
   push('s'+shape,8+shape%3,m.premultiply(frame),b.palette,false,false,b.stoneShade);
  }
  if(!plan.leaf.length)return;
  const root=new T.Group(),hinge=new T.Group(),sign=b.hinge==='end'?-1:1;
  root.position.set(b.x*cell,0,b.z*cell);
  root.rotation.y=Number.isInteger(b.x)?0:Math.PI/2;
  hinge.position.x=-sign*b.width*cell/2;
  hinge.userData.openAngle=-sign*Math.PI/2;
  if(opened?opened.has(b.id):b.open)hinge.rotation.y=hinge.userData.openAngle;
  for(const part of plan.leaf){
   const [key,tone,m]=partMatrix(part);
   const piece=new T.Mesh(primitive(key),new T.MeshLambertMaterial({color:paint(b.palette,tone),flatShading:true}));
   piece.applyMatrix4(m);piece.position.x-=hinge.position.x;
   if(b.rotation===Math.PI||b.rotation<0)piece.position.z*=-1;
   piece.castShadow=piece.receiveShadow=true;hinge.add(piece);
  }
  root.applyMatrix4(fitLot(b.inset,cell));
  root.add(hinge);scene.add(root);doors?.set(b.id,hinge);
 });
 if(!cut)for(const {homes,upper} of groups)homes.forEach(({x,z,width,depth},i)=>{
  const plan=upper[i],scale=height/plan.levels[0];
  const env=envelope(homes[i]);
  const center=new T.Matrix4().makeScale(cell/2*env.w/plan.spans[0],scale,cell/2*env.d/plan.spans[1])
   .setPosition((x+(width-1+env.x)/2)*cell,0,(z+(depth-1+env.z)/2)*cell);
  for(const r of homes[i].returns??[]){
   const top=plan.levels[Math.min(plan.levels.length,r.stories)-1]*scale;
   if(top<=height+1e-6)continue;
   const length=cell*r.length;
   const wall=new T.Matrix4().makeScale(r.vertical?.18:length,top-height,r.vertical?length:.18)
    .setPosition(r.x*cell,(height+top)/2,r.z*cell);
   push('box',0,wall,homes[i].palette,homes[i].walls==='brick',false,homes[i].stoneShade);
  }
  center.premultiply(fitLot(homes[i].inset,cell));
  plan.sides.forEach(({offset,parts},side)=>{
   const frame=center.clone().multiply(new T.Matrix4().makeRotationY(side*Math.PI/2))
    .multiply(new T.Matrix4().makeTranslation(0,0,offset));
   for(const [tone,u,v,w,a,b,c,n,tilt,angle=0] of parts){
    if(homes[i].walls==='oak'&&tone===11){boards(frame,u,v,w,a,b,c,homes[i].palette,.168);continue}
    const m=new T.Matrix4().makeRotationZ(angle).multiply(new T.Matrix4().makeRotationX(tilt))
     .scale(new T.Vector3(a,b,c)).setPosition(u,v,w);
    push(n?'y:'+n:'box',tone,m.premultiply(frame),homes[i].palette,false,homes[i].walls==='oak'&&tone===4,homes[i].stoneShade);
   }
  });
 });
 courses.emit(scene);
 for(const {key,items,finish,w,h} of batches.values()){
  const glass=items[0][0]===5;
  const geometry=primitive(key);
  if(finish==='oak')oakUV(geometry,2*w,2*h,items[0][0]);
  else if(finish&&finish!=='brick')wallUV(geometry,w,h);
  const mesh=new T.InstancedMesh(geometry,finish==='oak'?oakMaterial():new T.MeshLambertMaterial({map:finish&&finish!=='brick'?wallMap(finish):null,side:T.DoubleSide,transparent:glass,opacity:glass?.32:1,depthWrite:!glass}),items.length);
  items.forEach(([tone,m,palette,shade],i)=>{mesh.setMatrixAt(i,m);mesh.setColorAt(i,finish==='brick'?new T.Color(mortar):paint(palette,tone,undefined,shade))});
  mesh.userData.wallFinish=finish;mesh.name='GenerateHouse '+key;mesh.castShadow=!glass;mesh.receiveShadow=true;scene.add(mesh);
 }
}
export function placeHomes(scene,groups,cell,height,cut=false,doors,opened){
 placeFacades(scene,groups,cell,doors,opened,cut,height);
 if(cut)return 0;
 let count=0;
 for(const {homes,upper} of groups)homes.forEach(({x,z,width,depth,front},i)=>{
  const p=new T.Object3D();
  p.position.set((x+(width-1)/2)*cell,height,(z+(depth-1)/2)*cell);
  const env=envelope(homes[i]);
  p.scale.set(env.w*cell/2,.12,env.d*cell/2);
  const sill=new T.Mesh(new T.BoxGeometry(),new T.MeshLambertMaterial({color:paint(homes[i].palette,4)}));
  sill.position.copy(p.position).add(new T.Vector3(env.x*cell/2,0,env.z*cell/2));sill.scale.copy(p.scale);sill.castShadow=sill.receiveShadow=true;
  const fit=fitLot(homes[i].inset,cell);
  sill.applyMatrix4(fit);
  if(!masonryHome(homes[i]))scene.add(sill);
  const home=homes[i],turn="senw".indexOf(roofFacing(home));
  // A lower storey has no party wall at this eave. Keep the whole
  // projecting course above it, including the tiles between the corners.
  const plan=upper[i].roof,limits=plan.limits.slice();
  const sides=[1,3].map(side=>{
   const spans=home.cuts[(turn+side)%4].filter(([, ,stories])=>stories>=upper[i].levels.length);
   if(!spans.length)limits[side]=null;
   const half=roofFacing(home).match(/[ew]/)?home.width:home.depth;
   return spans.some(([a,b])=>a<=-half&&b>=half)?[]:spans;
  });
  const roof=makeRoof({...plan,limits,shade:home.stoneShade},home.palette,sides,home.roofColor||(home.walls==='cathedral'?'slateBlue':undefined),home.walls==='brick',height/2.353889);
  roof.position.set(p.position.x,0,p.position.z);
  roof.rotation.y={s:0,w:-Math.PI/2,n:Math.PI,e:Math.PI/2}[roofFacing(homes[i])];
  roof.scale.set(cell/2,height/2.353889,cell/2);roof.applyMatrix4(fit);scene.add(roof);
  if(home.alderwickGothic){
   const facade=earlyGothicFront();
   facade.position.set(p.position.x,0,(z+depth-.5)*cell+.32*cell/3);
   facade.scale.set(cell/3,height/3.5,cell/3);
   facade.applyMatrix4(fit);
   scene.add(facade);
  }

  count++;
 });
 if(count){
  const sun=new T.DirectionalLight(0xffedd5,1.85);sun.position.set(5,9,3);scene.add(sun);
 }
 return count;
}

// Blender XY ground plane -> Three XZ, preserving handedness.
export function makeRoof({parts,faces,limits,shade,mantle,chimney,windows=[],rocks=[]},palette,sideCuts=[],roofColor,brick=false,verticalScale=1.5){
 const root=new T.Group(),positions=[],colors=[];
 root.name='GenerateHouse roof';
 const material=new T.MeshLambertMaterial({side:T.DoubleSide});
 const boxes=new T.InstancedMesh(new T.BoxGeometry(),material,parts.length);
 const [south,east,north,west]=(limits||[null,null,null,null]).map(v=>v??Infinity);
 // Split polygons at the actual wall planes. Projecting eaves retain
 // their pitch outside the shared span, including the exposed corners.
 function clip(poly,distance){
  const out=[];
  let a=poly.at(-1),da=distance(a);
  for(const b of poly){
   const db=distance(b);
   if((da<0)!==(db<0))out.push(a.clone().lerp(b,da/(da-db)));
   if(db>=0)out.push(b);
   a=b;da=db;
  }
  return out;
 }
 const planes=[];
 if(isFinite(south))planes.push([p=>south-p.z]);
 if(isFinite(north))planes.push([p=>north+p.z]);
 for(const [i,limit] of [east,west].entries()){
  if(!isFinite(limit))continue;
  const sign=i?-1:1,plane=p=>limit-sign*p.x;
  if(!sideCuts[i]?.length)planes.push([plane]);
  else for(const [lo,hi] of sideCuts[i])planes.push([plane,p=>-sign*p.z-lo+.06,p=>hi+sign*p.z+.06]);
 }
 const stack=[];
 function polygon(poly,c,target=positions){
  let pieces=[poly];
  for(const [plane,low,high] of planes){
   const next=[];
   for(const piece of pieces){
    if(piece.every(p=>plane(p)>=0)){next.push(piece);continue}
    next.push(clip(piece,plane));
    if(low){
     const beyond=clip(piece,p=>-plane(p));
     if(beyond.length>=3)next.push(clip(beyond,p=>-low(p)),clip(beyond,p=>-high(p)));
    }
   }
   pieces=next.filter(piece=>piece.length>=3);
  }
  for(const piece of pieces)for(let i=2;i<piece.length;i++){
   for(const v of [piece[0],piece[i-1],piece[i]]){
    target.push(v.x,v.y,v.z);if(target===positions)colors.push(c.r,c.g,c.b);
   }
  }
 }
 if(mantle)drawThatch(mantle,polygon);
 // Only the tiles crossing a party wall need their own trimmed vertices.
 const cube=boxes.geometry;
 boxes.count=0;
 parts.forEach(([tone,x,y,z,w,d,h,yaw,angle],index)=>{
  const m=new T.Matrix4().makeRotationY(-yaw).multiply(new T.Matrix4().makeRotationZ(-angle))
   .scale(new T.Vector3(w,h,d)).setPosition(-x,z,y);
  const c=paint(palette,tone,roofColor,shade),radius=Math.hypot(w,d,h)/2;
  const isStack=chimney&&index>=chimney.firstPart;
  if(isStack||-x+radius>east||x+radius>west||y+radius>south||-y+radius>north){
   for(let i=0;i<cube.index.count;i+=3){
    polygon([0,1,2].map(j=>new T.Vector3().fromBufferAttribute(cube.attributes.position,cube.index.getX(i+j)).applyMatrix4(m)),c,isStack?stack:positions);
   }
  }else{
   boxes.setMatrixAt(boxes.count,m);boxes.setColorAt(boxes.count++,c);
  }
 });
 const masonry=[],shades=[],oakPanels=[],oakColors=[],oakCoords=[];
 function stoneVertex(x,y,z,tone){
  masonry.push(x,y,z);
  const c=brick?new T.Color(mortar):paint(palette,tone,undefined,shade);
  shades.push(c.r,c.g,c.b);
 }
 for(const [shape,x,y,z,r] of rocks){
  const [p,indices]=stones[shape];
  for(const k of indices)stoneVertex(-x+p[k*3]*r,z+p[k*3+1]*r,y+p[k*3+2]*r,8+shape%3);
 }
 for(const [index,[tone,...v]] of faces.entries()){
  if(chimney&&index>=chimney.firstFace){
   polygon([0,3,6,9].map(i=>new T.Vector3(-v[i],v[i+2],v[i+1])),null,stack);
   continue;
  }
  if(tone>=17){
   const color=paint(palette,tone,undefined,shade);
   for(const i of [0,3,6,0,6,9]){
    oakPanels.push(-v[i],v[i+2],v[i+1]);
    oakColors.push(color.r,color.g,color.b);
    oakCoords.push(-v[i]*1.5/2.4,v[i+2]*verticalScale/1.35);
   }
   continue;
  }
  if(tone===16){
   for(const i of [0,3,6,0,6,9])stoneVertex(-v[i],v[i+2],v[i+1],0);
   continue;
  }
  polygon([0,3,6,9].map(i=>new T.Vector3(-v[i],v[i+2],v[i+1])),paint(palette,tone,roofColor,shade));
 }
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(positions,3));
 g.setAttribute('color',new T.Float32BufferAttribute(colors,3));
 g.computeVertexNormals();
 const shell=new T.Mesh(g,new T.MeshLambertMaterial({side:T.DoubleSide,vertexColors:true}));
 boxes.castShadow=boxes.receiveShadow=shell.castShadow=shell.receiveShadow=true;
 if(masonry.length){
  const panel=new T.BufferGeometry();
  panel.setAttribute('position',new T.Float32BufferAttribute(masonry,3));
  panel.setAttribute('color',new T.Float32BufferAttribute(shades,3));
  panel.computeVertexNormals();
  if(brick){
   const courses=brickCourses();
   for(const sign of [-1,1]){
    const strips=faces.filter(q=>q[0]===16&&q[2]*sign>0&&q[7]>0);
    if(!strips.length)continue;
    const base=strips[0][3],peak=strips[0][12],z=Math.abs(strips[0][2]);
    const frame=new T.Matrix4().makeRotationY(sign>0?0:Math.PI).scale(new T.Vector3(1/1.5,1/verticalScale,1/1.5));
    const win=windows.find(([,y])=>Math.abs(y-sign*(z+.07))<.001);
    for(let i=0; base+(i+.5)*.15/verticalScale<peak;i++){
     const low=base*verticalScale+i*.15,high=low+.15,mid=(low+.075)/verticalScale;
     const q=strips.find(v=>v[12]>=mid&&v[9]<=mid);
     // Below the eave the gable starts with a full-width rectangular band.
     const half=1.5*(q?q[10]+(q[7]-q[10])*(q[12]-mid)/(q[12]-q[9]):strips.at(-1)[7]);
     const run=(l,r)=>courses.row(frame,l,r,low,high,z*1.5,i);
     if(win&&Math.abs(win[2]-mid)<.4){
      const pane=parts.find(v=>v[0]===12&&v[2]===win[1]);
      const center=-sign*win[0]*1.5,w=(pane?.[4]??.5)*.75;
      run(-half,center-w);run(center+w,half);
     }else run(-half,half);
    }
   }
   courses.emit(root);
  }else wallUV(panel,.75,.75);
  const gable=new T.Mesh(panel,new T.MeshLambertMaterial({map:brick?null:wallMap('rock'),side:T.DoubleSide,vertexColors:true}));
  gable.castShadow=gable.receiveShadow=true;
  root.add(gable);
 }
 if(oakPanels.length){
  const panel=new T.BufferGeometry();
  panel.setAttribute('position',new T.Float32BufferAttribute(oakPanels,3));
  panel.setAttribute('color',new T.Float32BufferAttribute(oakColors,3));
  panel.setAttribute('uv',new T.Float32BufferAttribute(oakCoords,2));
  panel.computeVertexNormals();
  const gable=new T.Mesh(panel,oakMaterial(true));
  gable.castShadow=gable.receiveShadow=true;
  root.add(gable);
 }
 if(stack.length){
  const geometry=new T.BufferGeometry();
  geometry.setAttribute('position',new T.Float32BufferAttribute(stack,3));
  geometry.computeVertexNormals();
  // Project onto the dominant face at the same half-repeat per metre as the walls.
  const {position,normal}=geometry.attributes,uv=[];
  for(let i=0;i<position.count;i++){
   const x=position.getX(i)*.75,z=position.getZ(i)*.75,y=position.getY(i)*verticalScale/2;
   uv.push(Math.abs(normal.getX(i))>.7?z:x,Math.abs(normal.getY(i))>.7?z:y);
  }
  geometry.setAttribute('uv',new T.Float32BufferAttribute(uv,2));
  const mesh=new T.Mesh(geometry,new T.MeshLambertMaterial({color:paint(palette,0,undefined,shade),map:wallMap('rock'),side:T.DoubleSide}));
  mesh.name='GenerateHouse stone chimney';
  mesh.castShadow=mesh.receiveShadow=true;
  root.add(mesh);
 }
 root.add(shell,boxes);
 return root;
}

// Build the reed surface directly in the viewer to avoid shipping thousands
// of strand coordinates over the editor bridge. All faces use party-wall clipping.
function drawThatch({X,Y,base,rise,hip,inset,pad,seed,roofType},polygon){
 const color=new T.Color({straw:0xc89a5c,reed:0x98714e,aged:0x99846a}[roofType]);
 const ridge=Y+pad-inset,edge=1+pad/X;
 let state=Math.trunc(seed*109+X*137+Y*37);
 const rand=()=>((state=(Math.imul(state,1664525)+1013904223)>>>0)/4294967296);
 const tint=k=>color.clone().multiplyScalar(k);
 const point=(x,z,t,lift)=>new T.Vector3(x,base+rise*(1-t)+lift+
   .044*Math.sin(z*3.2+x*.7)*t+.021*Math.cos(x*4.1+z*5)*t,z);
 const length=t=>ridge+inset*(hip?Math.min(1,t/hip):0);
 function slope(end,sign,span,stop){
  const at=(u,t,h)=>end?point(u*X*t,sign*length(t),t,h):point(sign*X*t,u*length(t),t,h);
  const panel=(a,b,t,v,h,k,c)=>polygon([at(a,t,h),at(b,t,h),at(b,v,k),at(a,v,k)],tint(c));
  const courses=Math.ceil(Math.hypot(end?inset:X,rise*stop)/.65);
  const breaks=Array.from({length:courses+1},(_,i)=>i*stop/courses);
  if(!end&&hip&&!breaks.includes(hip))breaks.push(hip);
  breaks.sort((a,b)=>a-b);
  const count=Math.ceil(span/.17);
  for(let j=0;j<breaks.length-1;j++){
   const t=breaks[j],v=breaks[j+1],last=j===breaks.length-2;
   let left=-1;
   for(let i=1;i<=count;i++){
    const right=i===count?1:-1+2*(i+.45*(j%2)+.24*(rand()-.5))/count;
    const mid=(left+right)/2,shade=.83+rand()*.29;
    const tip=v+(last||v===hip?0:Math.min(.023,(v-t)*.2)*rand());
    // A continuous bed sits under the staggered ends of each bundle.
    panel(left,right,t,v,0,0,.5);
    panel(left,right,t,v,.14,.14,.69);
    const crown=.225+.048*rand(),toe=crown-.036;
    for(const [a,b,h,k] of [[left,mid,toe,crown],[mid,right,crown,toe]]){
     polygon([at(a,t,.165),at(b,t,.165),at(b,tip,k),at(a,tip,h)],tint(shade));
     polygon([at(a,tip,h),at(b,tip,k),at(b,tip,.134),at(a,tip,.134)],tint(shade*.66));
    }
    if(last)panel(left,right,v,v,.14,0,.54);
    left=right;
   }
  }
 }
 for(const sign of [-1,1]){
  slope(false,sign,2*(Y+pad),edge);
  if(hip)slope(true,sign,2*X*hip,hip);
  if(hip<1)for(const side of [-1,1])for(let i=0;i<16;i++){
   const p=(u,h)=>point(side*X*u,sign*(Y+pad),u,h);
   const a=hip+(edge-hip)*i/16,b=hip+(edge-hip)*(i+1)/16;
   polygon([p(a,0),p(b,0),p(b,.21),p(a,.21)],tint(.65+.18*rand()));
  }
 }
 const bands=Math.ceil(2*ridge/.18);
 for(let i=0;i<bands;i++){
  const z=ridge*(2*i/bands-1),next=z+2*ridge/bands;
  const cap=(j,y)=>new T.Vector3(.2*Math.cos(j*Math.PI/6),base+rise+.1+.21*Math.sin(j*Math.PI/6),y);
  const shade=.95+.2*rand();
  for(let j=0;j<6;j++)polygon([cap(j,z),cap(j+1,z),cap(j+1,next),cap(j,next)],tint(shade));
  if(i===0||i===bands-1)polygon(Array.from({length:7},(_,j)=>cap(j,i?next:z)),tint(.64));
 }
}

// South front of Alderwick's eight-bay cathedral. Dimensions in exploration metres.
function earlyGothicFront(){
let g=new T.Group()
let stone=wallMap('rock'),M={};
function mesh(geo,x,y,z,k){let m=M[k]??=new T.MeshLambertMaterial({color:k,map:[wall,trim,base].includes(k)?stone:null,side:T.DoubleSide});let o=new T.Mesh(geo,m);g.add(o);o.position.set(x,y,z);o.castShadow=o.receiveShadow=true;return o}
let wall=0xbba68b,trim=0xead5ad,base=0x88725c,roof=0x394b60,ink=0x221f20,glass=0x32526d,gold=0xca914d;
function box(x,y,z,w,h,d,k=wall){let b=new T.BoxGeometry(w,h,d);let uv=b.attributes.uv;for(let i=0;i<24;i++){let j=i>>3;uv.setXY(i,uv.getX(i)*(j? w:d)/4,uv.getY(i)*(j===1?d:h)/4)}return mesh(b,x,y,z,k)}
function bar(x,y,X,Y,z,w,d,k){box((x+X)/2,(y+Y)/2,z,Math.hypot(X-x,Y-y)+.01,w,d,k).rotation.z=Math.atan2(Y-y,X-x)}
function ring(x,y,z,r,t,k){mesh(new T.TorusGeometry(r,t,8,40),x,y,z,k)}
function disc(x,y,z,r,k){mesh(new T.CircleGeometry(r,40),x,y,z,k)}

function arch(x,y,z,w,h,door=false,point=true){
const a=w/2,t=Math.min(.22,w*.12),s=y+h-a*(point?1.64:1),pts=[];
for(let i=0;i<=16;i++){let u=(i-8)/8;pts.push(new T.Vector2(x+a*u,s+a*Math.sqrt(Math.max(0,point?3.61-(.9+Math.abs(u))**2:1-u*u))))}
let outline=new T.Shape([new T.Vector2(x-a,y),...pts,new T.Vector2(x+a,y)]);
mesh(new T.ShapeGeometry(outline),0,0,z,door?0x522f21:glass);
for(let i=1;i<pts.length;i++){let p=pts[i-1],q=pts[i];bar(p.x,p.y,q.x,q.y,z+.06,t,.22,trim)}
for(let j of [-1,1]){
box(x+j*a,(s+y)/2,z+.06,t,s-y,.24,trim);
box(x+j*a,s,z+.08,t*1.65,t,.32,trim);
}
box(x,y,z+.08,w+t*2,t,.32,trim);
box(x,(y+s)/2,z+.05,.06,s-y,.1,door?ink:trim);
for(let b of [.22,.75])box(x,y+(s-y)*b,z+.04,w,.07,.09,door?ink:base);
if(door){
for(let i=-5;i<=5;i++)box(i*w/12,(s+y)/2,z+.013,.022,s-y,.025,ink);
for(let j of [-1,1]){ring(j*.28,y+1.5,z+.12,.11,.027,gold);box(j*(a+.35),(s+y)/2,z+.13,.35,s-y,.54,trim)}
for(let i=1;i<pts.length;i++){let p=pts[i-1],q=pts[i];bar(p.x*1.22,s+(p.y-s)*1.22,q.x*1.22,s+(q.y-s)*1.22,z+.14,.32,.55,i%2?wall:trim)}
box(0,s,z+.06,w,.13,.14,ink)
}else{for(let j of [-1,1])bar(x,s,x+j*a*.7,s+a*.61,z+.06,.06,.08,trim)}
}
function rose(y,z,r){
disc(0,y,z,r,ink);ring(0,y,z,r,.17,trim);ring(0,y,z,r*.89,.06,base)
for(let i=0;i<12;i++){let a=i*Math.PI/6,x=r*.68*Math.cos(a),v=y+r*.68*Math.sin(a);disc(x,v,z+.03,r*.17,i%2?0x803e37:0x365779);ring(x,v,z+.04,r*.17,.05,trim);bar(0,y,x*.75,y+(v-y)*.75,z+.05,.075,.09,trim)}
disc(0,y,z+.13,r*.26,glass);ring(0,y,z+.12,r*.26,.07,trim);disc(0,y,z+.14,r*.12,gold)
}
function peak(x,y,z,r,h,n=4){let o=mesh(new T.ConeGeometry(r,h,n),x,y+h/2,z,roof);o.rotation.y=Math.PI/n;box(x,y+h+.2,z,.07,.75,.07,gold);box(x,y+h+.27,z,.42,.065,.07,gold)}
const H=16,W=5,B=9.6,D=7.1,L=12;
box(0,L/2,-.28,2*D,L,1.25);
box(0, .45,.43,D*2,.9,.25,base)

let top=L+(5)
let shp=new T.Shape([new T.Vector2(-D,L),new T.Vector2(0,top),new T.Vector2(D,L)])
mesh(new T.ExtrudeGeometry(shp,{depth:5,bevelEnabled:false}),0,0,-4.65,wall)
for(let j of [-1,1]){bar(0,top,j*(D+.4),L-.21,-2.6,.36,6.5,roof);bar(0,top-.31,j*D,L-.34,.41,.24,.36,trim)}
box(0,top+.49,0,.14,1.5,.14,gold);box(0,top+.62,0,.85,.14,.14,gold)
rose(9.6,.49,2.58)

box(0,L-.1,.4,2*D,.29,.36,trim);
box(0,5.51,.42,2*D,.18,.24,base);
for(let i=0;i<3;i++)box(0,.085+i*.17,1.03,6.8-i*.4,.17,2.6-i*.62,base)
arch(0,.5,.64,3.45,5.12,true)
for(let j of [-1,1]){
let x=B*j;
for(let level of [1.2,6.1])arch(j*(D+3.24)/2,level,.44,1.56,level>5?L-6.8:3.51)
for(let u of [3.27,D-.12,12.06]){
let z=u===3.27?1.01:1.95,height=u===3.27?L-.5:H-4.2
for(let i=0;i<3;i++){let h=height*(3-i)/3;box(j*u,h/2,z-i*.21,1.15-i*.18,h,1.28,wall);box(j*u,h,z-i*.21,1.24-i*.18,.18,1.38,trim)}
peak(j*u,height,z-.42,.64,2)
}
// The east tower spans Alderwick's working h:34,21 entrance.
if(j>0){
 box(x,(H+3.3)/2,-1,W,H-3.3,W)
 box(8.3,1.65,-1,2.4,3.3,W)
 box(11.8,1.65,-1,.6,3.3,W)
 box(10.5,3.36,1.56,2.28,.32,.45,trim)
}else box(x,H/2,-1,W,H,W)
for(let y of [j>0?3.7:.36,5.5,H-4.15,H-.35,H])box(x,y,-1,W+.35,y===.36?.72:.26,W+.35,y===H-.35?base:trim)
for(let side of [0,j*Math.PI/2]){
let old=g,local=new T.Group();old.add(local);local.position.set(x,0,-1);local.rotation.y=side;g=local;
for(let v of [-1,1]){arch(.84*v,H-3.7,W/2+.04,1.22,3);box(v*(W/2-.36),H/2,W/2+.01,.38,H,.26,wall)}
for(let y of (j>0&&side===0?[6.1]:[1.3,6.1]))arch(0,y,W/2+.05,1.15, y<2?3.3:H-10.8)
g=old}
peak(x,H,-1,2.68,9,8);for(let a of [-1,1])for(let b of [-1,1]){box(x+a*2.07,H+.4,-1+b*2.07,.79,1.1,.79,trim);peak(x+a*2.07,H+.9,-1+b*2.07,.68,3.05)}
}

// Batch static ornament by finish, retaining the authored normals and stone UVs.
g.updateMatrixWorld(true)
const root=new T.Group()
root.name='Alderwick Early Gothic'
const batches=new Map()
g.traverse(o=>{
 if(!o.isMesh)return
 const mat=o.material
 if(!batches.has(mat))batches.set(mat,{position:[],normal:[],uv:[],indices:[]})
 const batch=batches.get(mat),offset=batch.position.length/3
 const geom=o.geometry.applyMatrix4(o.matrixWorld)
 for(const attr of ['position','normal','uv'])batch[attr].push(...geom.attributes[attr].array)
 const idx=geom.index
 for(let i=0;i<(idx?.count??geom.attributes.position.count);i++)batch.indices.push(offset+(idx?idx.getX(i):i))
 geom.dispose()
})
for(const [mat,batch] of batches){
 const geom=new T.BufferGeometry()
 for(const attr of ['position','normal','uv'])geom.setAttribute(attr,new T.Float32BufferAttribute(batch[attr],attr==='uv'?2:3))
 geom.setIndex(batch.indices)
 const part=new T.Mesh(geom,mat)
 part.castShadow=part.receiveShadow=true
 root.add(part)
}
return root
}
