import assert from 'node:assert/strict';
import fs from 'node:fs';
import {registerHooks} from 'node:module';
const root=new URL('../',import.meta.url),three=new URL('assets/vendor/three/three.module.min.js',root).href;
registerHooks({resolve(s,c,next){return s==='three'?{url:three,shortCircuit:true}:next(s,c);}});
globalThis.ProgressEvent=class{constructor(type,data){Object.assign(this,{type},data);}};
globalThis.FileReader=class{readAsArrayBuffer(b){b.arrayBuffer().then(r=>{this.result=r;this.onloadend?.();});}};
const THREE=await import(three),{GLTFLoader}=await import(new URL('assets/vendor/three/addons/loaders/GLTFLoader.js',root)),{GLTFExporter}=await import(new URL('assets/vendor/three/addons/exporters/GLTFExporter.js',root)),{clone}=await import(new URL('assets/vendor/three/addons/utils/SkeletonUtils.js',root));
const {preset,validateDesign,assembleParts,applyShape,adaptAnimation}=await import(new URL('js/synty-workshop-core.mjs',root));
const base=new URL('assets/characters/synty-starter/',root),catalog=JSON.parse(fs.readFileSync(new URL('catalog.json',base))),loader=new GLTFLoader(),cache=new Map();
async function load(file){if(!cache.has(file)){const bytes=fs.readFileSync(new URL(file,base));cache.set(file,loader.parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),''));}return cache.get(file);}

// Stormbloom. Commissioned local wardrobe. Source heads and hands stay in the licensed project.
// Dye order: outer wool, undershirt, lower garment, leather, edging, metal and boots.
const dyes={
 Madder:'953b31 e8c798 453133 66381e db924b c69950 43261d',
 Woad:'36567a d7c9a7 403f4a 784227 9eb4b0 cb9f52 46291f',
 Moss:'4d653d c2aa77 383933 74412b e5bb65 b58543 452e23',
 Plum:'673951 ead2ac 352839 64342b cb8b91 e4b868 382322',
 Ochre:'b0792b e7c89a 40362f 5a3121 773729 ce9848 3b261e',
 Teal:'286360 e0ceaa 33444c 804125 b79250 dab762 462b22',
 Hearth:'72432e c4ac86 453c37 4b2b1b 9a693f bd9052 34261d',
 Slate:'444757 cabbaa 262733 4e3025 91413a bdc0b3 302225',
 Heather:'805b70 e9d2bb 433946 65402c bf9381 d3aa66 41291e',
 Saffron:'c48e3f f0dbb1 523725 804024 397271 c99946 482819',
 Linen:'cbb48d f4e6c8 524132 74402c 5d785d b89254 412b21',
 Wine:'712536 e5c193 362941 512726 ce964a edc35c 32221e'
};
const palettes=Object.fromEntries(Object.entries(dyes).map(([k,v])=>[k,v.split(' ')]));
const slots={
 top:['Kirtle','Doublet','Laced vest','Work shirt','Leather jerkin','Guild coat'],
 bottom:['Long skirt','Walking skirt','Breeches','Hose','Striped skirt'],
 collar:['Open','Kerchief','Mantle','Ruff','Hood'],
 belt:['Plain','Purse','Apron','Tools','Sash'],
 boots:['Shoes','High boots','Cuffed boots']
};
// Width, height, hair, brows, nose, beard, skin, hair tint, outfit, dye.
const people=[
 ['Ada','Baker',1.07,.935,10,3,1,0,'d3926a','523026','00020','Linen'],
 ['Nell','Fishmonger',.94,.974,4,5,5,0,'aa6947','2e2323','31112','Teal'],
 ['Maud','Innkeeper',1.13,.967,8,8,3,0,'e7aa80','853e25','20420','Madder'],
 ['Ida','Dyer',.91,.934,1,7,2,0,'88533a','241a19','14140','Plum'],
 ['Rowan','Courier',.97,1.01,7,1,6,0,'efb18b','ad592a','22411','Moss'],
 ['Bea','Weaver',1.04,.917,5,2,1,0,'be794d','352325','01210','Woad'],
 ['Sabine','Chandler',.96,.98,9,6,4,0,'76432e','201a1d','34031','Ochre'],
 ['Agnes','Guild elder',1.06,.946,3,4,3,0,'ce9574','aaa397','50340','Wine'],
 ['Will','Cooper',1.12,1.013,6,3,1,3,'ce9066','4c291c','32032','Hearth'],
 ['Tomas','Apothecary',.94,1.055,3,5,4,4,'b87957','272023','53110','Teal'],
 ['Hugh','Smith',1.16,1.025,0,7,6,2,'864b34','231b1a','42021','Slate'],
 ['Giles','Clerk',.91,.968,2,1,1,0,'e2a483','ae713d','13300','Woad'],
 ['Orin','Boatman',1.03,.994,8,2,3,5,'cf8961','953f25','32442','Madder'],
 ['Bram','Carter',1.09,.949,1,8,2,6,'e2ab80','928776','42211','Moss'],
 ['Joss','Tailor',.96,1.008,5,4,5,0,'985838','21191a','23030','Saffron'],
 ['Edric','Alderman',1.08,1.06,6,6,7,10,'d09a78','aea69e','52341','Wine']
].map(([name,job,w,h,hair,brow,nose,beard,skin,dark,look,dye],i)=>({id:(i<8?'F':'M')+String(i%8+1).padStart(2,'0'),name,job,w,h,hair,brow,nose,beard,skin,dark,look,dye,sex:i<8?'F':'M'}));
const dir=new URL('.local/storm-folk/',root);
fs.mkdirSync(dir,{recursive:true});
const donors=await Promise.all(catalog.animations.slice(0,2).map(a=>load(a.file)));
const V=THREE.Vector3,vec=(...a)=>new V(...a),col=s=>new THREE.Color('#'+s),clamp=x=>Math.max(0,Math.min(1,x));
const fabric=new THREE.MeshStandardMaterial({vertexColors:true,side:THREE.DoubleSide,roughness:.93});
fabric.name='Stormbloom dyes';
const between=(a,b,t)=>({[a]:1-clamp(t),[b]:clamp(t)});
const trunk=y=>y<.98?between('pelvis','spine_01',(y-.93)/.05):y<1.06?between('spine_01','spine_02',(y-.98)/.08):between('spine_02','spine_03',(y-1.06)/.14);
let group,bones,rig,indices,colors,sex,body,geo;
function start(){geo={p:[],w:[],j:[],c:[],uv:[],idx:[]}}
function vertex(p,wt,key,shade=1){
 const pairs=Object.entries(wt).filter(([k,x])=>x>1e-6);
 const sum=pairs.reduce((s,[k,v])=>s+v,0);
 assert(sum>0&&pairs.length<=4);
 for(let i=0;i<4;i++){
  let [name,x]=pairs[i]||['root',0];assert(indices.has(name),name);geo.j.push(indices.get(name));geo.w.push(x/sum);
 }
 const color=typeof key==='number'?colors[key]:key;
 geo.c.push(...color.clone().multiplyScalar(shade).toArray());
 geo.uv.push(typeof key==='number'?(key+.5)/8:.99,shade*.5);
 geo.p.push(...p.toArray());return geo.p.length/3-1;
}
function emit(name){
 if(!geo.p.length)return;
 const g=new THREE.BufferGeometry();
 for(const [key,a,n] of [['position','p',3],['color','c',3],['skinIndex','j',4],['skinWeight','w',4],['uv','uv',2]])g.setAttribute(key,key==='skinIndex'?new THREE.Uint16BufferAttribute(geo[a],n):new THREE.Float32BufferAttribute(geo[a],n));
 g.setIndex(geo.idx);g.computeVertexNormals();
 const m=new THREE.SkinnedMesh(g,fabric);m.name=name;group.add(m);m.bind(rig,new THREE.Matrix4());m.frustumCulled=false;
}
function face(a,b,c,d,key,wt,shade=1){
 const add=p=>vertex(p,typeof wt==='function'?wt(p):wt,key,shade);
 const i=add(a),j=add(b),k=add(c);geo.idx.push(i,j,k);if(d)geo.idx.push(i,k,add(d));
}
// A closed piecewise elliptical profile. Each row is [height, half width, half depth, z, x, pleat].
function turn(rows,key,weights=pt=>trunk(pt.y),n=14,project=p=>p,cut=0){
 const point=(r,i)=>{
  const [y,w,d,z=-.021,x=0,f=0]=r,a=i*2*Math.PI/n,k=1+(i%2?f:-f);
  return project(vec(x+w*k*Math.sin(a),y,z+d*k*Math.cos(a)));
 };
 for(let j=1;j<rows.length;j++)for(let i=-Math.floor(n/2);i<Math.ceil(n/2);i++){
  if(cut&&Math.abs(i+.5)>cut)continue;
  let a=point(rows[j-1],i),b=point(rows[j-1],i+1),c=point(rows[j],i+1),d=point(rows[j],i);
  face(a,b,c,d,Array.isArray(key)?key[j-1]:key,weights,(i%2?1:.95)*(j===1?.93:1));
 }
 if(!cut)for(const j of [0,rows.length-1])for(let i=0;i<n;i++){
  let r=rows[j],c=project(vec(r[4]||0,r[0],r[3]??-.021));
  face(c,point(r,i+(j?0:1)),point(r,i+(j?1:0)),null,Array.isArray(key)?key[j?key.length-1:0]:key,weights,.82);
 }
}
function strap(a,b,r,key,weights=pt=>trunk(pt.y),n=6){
 const axis=b.clone().sub(a).normalize(),u=axis.clone().cross(Math.abs(axis.y)>.95?vec(1,0,0):vec(0,1,0)).normalize(),v=axis.clone().cross(u);
 const side=i=>u.clone().multiplyScalar(r*Math.cos(i*Math.PI*2/n)).addScaledVector(v,r*Math.sin(i*Math.PI*2/n));
 for(let i=0;i<n;i++){
  let p=side(i),q=side(i+1);
  face(p.clone().add(a),q.clone().add(a),q.add(b),p.add(b),key,weights);
 }
}
const pel={pelvis:1};
function top(k){
 const f=sex==='F',waist=f?.15:.166,bust=f?.19:.211;
 const z=f?.008:-.012;
 const front=f?.166:.139;
 const main=k===3?1:0;
 turn([[.952,.19,.147],[1.015,waist+.015,.134],[1.11,waist,.124],[1.246,bust,front,z],[1.356,.225,.135,-.017],[1.409,.201,.112,-.034],[1.454,.092,.086,-.038]],main);
 turn([[1.409,.122,.102,-.039],[1.439,.114,.096,-.039],[1.464,.088,.08,-.04]],k===4?4:1);
 // Front triangular insert and folded edge following the chest.
 const inset=[.025,.05,.077,.04,.026,.069][k];
 const seam=[[1.028,inset,.116],[1.116,inset,.11],[1.246,inset,front+z+.003],[1.356,inset*.88,.121],[1.425,.075,.067]];
 for(let j=1;j<seam.length;j++){
  const [y,x,q]=seam[j-1],[Y,X,Q]=seam[j];
  face(vec(-x,y,q),vec(x,y,q),vec(X,Y,Q),vec(-X,Y,Q),k===2||k===5?1:main,p=>trunk(p.y));
  for(const s of [-1,1])strap(vec(s*x,y,q),vec(s*X,Y,Q),k===5?.015:.009,k===3?3:4);
  if(k===2){
   for(const s of [-1,1])strap(vec(s*x,y,q+.006),vec(-s*X,Y,Q+.006),.005,3);
  }else if(k!==3)turn([[y,.014,.011,q+.009],[y+.023,.014,.011,q+.01]],5,undefined,7);
 }
 for(const s of [-1,1]){
  const b=s>0?'_l':'_r';
  const arm=pt=>{let x=Math.abs(pt.x);return x<.26?between('clavicle'+b,'upperarm'+b,(x-.126)/.134):x<.53?between('upperarm'+b,'lowerarm'+b,(x-.431)/.099):between('lowerarm'+b,'hand'+b,(x-.68)/.088)};
  const project=p=>vec(s*p.y,1.378-.032*p.y+p.x,-.049+p.z);
  const puff=[.088,.123,.102,.085,.112,.114][k],sleeve=k===1||k===5?0:1;
  const rows=[[.112,.061],[.2,.088],[.249,puff],[.323,puff*.93],[.36,.072],[.379,.071],[.442,.072],[.486,.065],[.54,.072],[.613,.061],[.663,.046],[.696,.05],[.728,.048]];
  const skin=body.skin;
  const shade=k===3?skin:sleeve;
  if(k===3)rows.splice(6,6,[.44,.08],[.468,.079],[.483,.056],[.55,.052],[.663,.038],[.696,.038]);
  turn(rows.map(([x,r])=>[x,r,r*.96,0]),[0,0,sleeve,sleeve,k===4?3:4,sleeve,sleeve,shade,shade,shade,k===3?skin:3,k===3?skin:4],arm,10,project);
  if(k===4)turn([[.158,.099,.112,0],[.217,.125,.122,0],[.28,.106,.102,0]],[3,4],arm,12,project);
  if(k===5)turn([[.562,.079,.078,0],[.578,.081,.079,0],[.709,.056,.056,0],[.729,.057,.057,0]],[4,0,4],arm,10,project);
 }
}
function legs(k){
 const skirt=k===0||k===1||k===4;
 for(const s of [-1,1]){
  let side=s>0?'_l':'_r';
  const wt=p=>p.y>.73?between('thigh'+side,'pelvis',(p.y-.73)/.19):between('calf'+side,'thigh'+side,(p.y-.392)/.095);
  let mid=k===2?.106:.089;
  const leggings=[[.115,.041,.045,-.044,s*.111],[.27,.061,.058,-.035,s*.108],[.395,.051,.059,-.021,s*.105],[.455,.058,.066,-.018,s*.105],[.49,mid*.82,.089,-.019,s*.102],[.655,mid,.114,-.022,s*.096],[.741,.082,.089,-.023,s*.091],[.82,.058,.066,-.018,s*.082],[.912,.049,.06,-.024,s*.074]];
  if(skirt){
   // Keep only the shins under a closed garment. The rest is hidden by the cloth.
   turn(leggings.slice(0,k===1?4:2),2,wt,10);
  }else turn(leggings,[2,2,2,k===2?4:2,2,2,2,2],wt,10);
 }
 if(skirt){
  const hem=k===1?.377:.181,r=k===1?.309:.366;
  const wt=p=>{
   const w=clamp(.5+p.x/.34),str=.82*clamp((.87-p.y)/.33),calf=clamp((.44-p.y)/.35);
   if(!calf)return {pelvis:1-str,thigh_l:w*str,thigh_r:(1-w)*str};
   return {pelvis:.27,thigh_l:w*.73*(1-calf),thigh_r:(1-w)*.73*(1-calf),[p.x>0?"calf_l":"calf_r"]:.73*calf};
  };
  turn([[hem,r,r*.92,-.03,0,.048],[hem+.025,r,r*.92,-.03,0,.048],[hem+.07,r-.008,r*.89,-.03,0,.05],[hem+.092,r-.012,r*.88,-.03,0,.05],[.68,.262,.208,-.02,0,.04],[.822,.232,.18,-.02,0,.025],[.964,.192,.15],[1.018,.165,.128]], [4,k===4?1:0,4,k===4?2:0,0,0,0],wt,24);
 }else{
  turn([[.752,.228,.187],[.787,.224,.182],[.931,.197,.151],[1.018,.17,.128]],[4,0,0],p=>between("pelvis",p.x>0?"thigh_l":"thigh_r",clamp((.91-p.y)/.205)*clamp(Math.abs(p.x)/.09)));
 }
}
function collar(k){
 if(k===0)return;
 if(k===3){
  turn([[1.395,.105,.091],[1.432,.179,.137,-.028,0,.12],[1.48,.16,.133,-.028,0,.1],[1.472,.078,.076,-.036]],1,undefined,28);
 }else{
  let r=k===1?.172:k===2?.269:.247;
  turn([[1.315,r,.168],[1.338,r+.002,.169],[1.415,r*.89,.142,-.03],[1.469,.136,.122,-.037],[1.49,.091,.097,-.043]],[4,k===1?4:2,k===1?4:2,4]);
  if(k===4)turn([[1.091,.041,.045,-.16],[1.278,.159,.097,-.173],[1.43,.129,.097,-.148],[1.475,.107,.063,-.118]],2);
  turn([[1.327,.025,.013,.152],[1.367,.026,.017,.151],[1.384,.011,.016,.143]],5,undefined,8);
 }
}
function belt(k){
 if(k===2){
  // Short leather bib with stitched pocket. Cut above the thigh for stride clearance.
  turn([[.697,.303,.256],[.735,.29,.245],[.859,.255,.206],[.94,.211,.163],[.982,.186,.148]],[4,3,3,3],pel,20,p=>p,3);
  for(let side of [-1,1]){
   strap(vec(side*.09,1.004,.126),vec(side*.109,1.234,.176),.018,3);
   strap(vec(side*.109,1.234,.176),vec(side*.126,1.4,.098),.017,3);
   strap(vec(side*.126,1.4,.098),vec(side*.119,1.437,-.026),.017,3);
  }
  face(vec(-.105,1.004,.126),vec(.105,1.004,.126),vec(.121,1.238,.206),vec(-.121,1.238,.206),3,p=>trunk(p.y));
  strap(vec(-.12,1.236,.206),vec(.12,1.236,.206),.008,4);
 }
 let key=k===4?4:3;
 turn([[.94,.205,.161],[.953,.205,.161],[1.012,.184,.151],[1.024,.181,.146]],[key,key,key],pel);
 if(k===4){
  face(vec(.039,.956,.146),vec(.128,.956,.131),vec(.218,.635,.172),vec(.13,.612,.21),4,pel);
 }else{
  for(let s of [-1,1]){
   strap(vec(-.051,.982+s*.033,.14),vec(.051,.982+s*.033,.14),.009,5,pel);
   strap(vec(s*.051,.948,.14),vec(s*.051,1.017,.14),.009,5,pel);
  }
 }
 if(k===1||k===3){
  turn([[.797,.057,.047,.107,-.19],[.826,.078,.072,.107,-.19],[.928,.077,.064,.107,-.19],[.968,.045,.032,.107,-.19]],[3,3,6],pel,9);
  turn([[.872,.071,.022,.16,-.19],[.938,.074,.036,.151,-.19]],6,pel,8);
  turn([[.895,.011,.01,.182,-.19],[.918,.011,.01,.182,-.19]],5,pel,6);
  if(k===3)for(let j=0;j<3;j++){
   let x=.123+j*.035;
   strap(vec(x,.794,.118),vec(x,.984,.118),.016,3,pel);
   strap(vec(x,.969,.118),vec(x+j*.008,1.068,.119),.012,j===1?5:4,pel);
  }
 }
}
function boots(k){
 for(let s of [-1,1]){
  const b=s>0?'_l':'_r', wt=p=>between('foot'+b,'calf'+b,(p.y-.072)/.076);
  const x=s*.111,h=[.156,.346,.279][k];
  turn([[0,.068,.155,.033,x],[.025,.068,.155,.033,x],[.069,.066,.151,.031,x],[.114,.061,.099,-.012,x],[.138,.058,.059,-.039,x]],[6,3,6,6],wt,12);
  turn([[.07,.061,.068,-.04,x],[h*.86,.072,.079,-.034,x],[h,.075,.082,-.034,x]],[6,3],wt,10);
  if(k===2)turn([[h-.055,.086,.087,-.034,x],[h+.013,.081,.087,-.034,x]],3,wt,10);
 }
}
const makers={top,bottom:legs,collar,belt,boots};
const part=(slot,i=1)=>catalog.parts.find(p=>p.slot===slot&&p.label==='Human '+String(i).padStart(2,'0'));
async function prepare(d){
 sex=d.sex;
 colors=palettes[d.dye].map(col);
 const ids={Torso:1,Head:1+(people.findIndex(p=>p.id===d.id)%3===2?1:0),EarLeft:1,EarRight:1,Hair:d.hair,FacialHair:d.beard,Nose:d.nose,EyebrowLeft:d.brow,EyebrowRight:d.brow,EyeLeft:1,EyeRight:1,Tongue:1,Teeth:1,HandLeft:1,HandRight:1};
 const entries=[];
 for(const [slot,i] of Object.entries(ids)){
  if(!i)continue;
  const p=part(slot,i);entries.push({id:p.id,slot:slot==='Torso'?'body':slot,scene:clone((await load(p.file)).scene)});
 }
 body=assembleParts(entries);group=body.root;group.name='Rig';
 applyShape(group,{shape:sex==='F'?1:0,size:0,muscle:0});group.updateMatrixWorld(true);
 bones=[...body.bones.values()];indices=new Map(bones.map((b,i)=>[b.name,i]));
 rig=new THREE.Skeleton(bones);rig.calculateInverses();
 const skin=col(d.skin),dark=col(d.dark);
 const fixed={Hair:dark,FacialHair:dark,EyebrowLeft:dark.clone().multiplyScalar(.52),EyebrowRight:dark.clone().multiplyScalar(.52),Teeth:col('e7d4ae'),Tongue:col('863c3a')};
 body.skin=skin;const toRemove=[];start();
 group.traverse(m=>{
  if(!m.isSkinnedMesh)return;
  const slot=m.userData.slot;toRemove.push(m);
  if(slot==='body')return;
  const {uv,skinIndex:si,skinWeight:sw}=m.geometry.attributes,idx=m.geometry.index;
  m.skeleton.update();const offset=geo.p.length/3;
  for(let i=0;i<uv.count;i++){
   const x=Math.floor(uv.getX(i)*32),y=Math.round(uv.getY(i)*32-.5);
   let color=fixed[slot]||skin;
   if(slot.startsWith('Eye'))color=y===27?col('fff5db'):y===21?col('392e21'):col('191519');
   if(slot==='Head'&&x===4&&y>26)color=skin.clone().lerp(col('872f26'),.63);
   if(slot==='Nose')color=skin.clone().multiplyScalar(.92);
   if(slot==='Head'&&x===31)color=col('4e2821');
   const p=m.getVertexPosition(i,vec()).applyMatrix4(m.matrixWorld),w={};
   for(let j=0;j<4;j++)if(sw.getComponent(i,j)>0)w[m.skeleton.bones[si.getComponent(i,j)].name]=sw.getComponent(i,j);
   vertex(p,w,color);
  }
  for(let j=0;j<idx.count;j++)geo.idx.push(offset+idx.getX(j));
 });
 for(const m of toRemove)m.removeFromParent();
 turn([[1.367,.078,.073,-.037],[1.547,.07,.068,-.037]],skin,p=>between('spine_03','neck_01',(p.y-1.414)/.081),10);
 emit('Identity');
}
function wear(look,all){
 for(const [i,[slot,make]] of Object.entries(makers).entries()){
  for(let k=0;k<slots[slot].length;k++)if(all||k===+look[i]){start();make(k);emit(slot+'_'+k)}
 }
}
async function exportModel(d,mode,filename){
 await prepare(d);
 wear(d.look,mode==='bank');
 const clips=donors.map((g,i)=>{let c=adaptAnimation(clone(g.scene),g.animations[0],group);c.name=catalog.animations[i].label;return c});
 const outer=new THREE.Group();outer.name=d.id+'_'+d.name;outer.add(group);
 if(mode!=='bank')outer.scale.set(d.w,d.h,d.w);
 const bytes=await new GLTFExporter().parseAsync(outer,{binary:true,animations:clips});
 const rt=await loader.parseAsync(bytes,'');
 const skins=[];rt.scene.traverse(o=>{if(o.isSkinnedMesh)skins.push(o)});
 assert(rt.animations.length===2);
 const mx=new THREE.AnimationMixer(rt.scene);let checks=0;
 for(const clip of rt.animations){
  let act=mx.clipAction(clip).play();
  for(let frame=0;frame<8;frame++){
   act.time=clip.duration*frame/8;mx.update(0);rt.scene.updateMatrixWorld(true);
   for(const m of skins){
    m.skeleton.update();const a=m.geometry.attributes;
    assert(a.skinWeight.itemSize===4);
    const p=vec();
    for(let j=0;j<a.position.count;j++){
     m.getVertexPosition(j,p).applyMatrix4(m.matrixWorld);
     assert(p.length()<2.6&&p.y>-.29,d.id+' '+clip.name+' '+m.name+' '+p.toArray());
     checks++;
    }
   }
  }
  mx.stopAllAction();
 }
 fs.writeFileSync(new URL(filename,dir),new Uint8Array(bytes));
 console.log(filename,skins.length,'pieces',bones.length,'bones',checks,'samples');
}
const arg=process.argv.slice(2);
const diagnostic=arg.includes('--diagnostic');
if(arg[0]==='--fit'){
 const d=people.find(p=>p.id===arg[1]),look=arg[2],dye=arg[3];
 assert(d&&palettes[dye]&&/^\d{5}$/.test(look)&&Object.values(slots).every((a,i)=>a[+look[i]]),'Choose a base, five garment indices, and a dye name from catalog.json');
 await exportModel({...d,look,dye},'dressed',d.id+'-'+look+'-'+dye+'.glb');
}else{
 for(const d of diagnostic?[people[0],people[8]]:people)await exportModel(d,'dressed',d.id+'-'+d.name+'.glb');
 for(const d of [people[0],people[8]])await exportModel(d,'bank',d.sex+'-wardrobe.glb');
 fs.writeFileSync(new URL('catalog.json',dir),JSON.stringify({people:diagnostic?[people[0],people[8]]:people,slots,palettes},null,2));
}

