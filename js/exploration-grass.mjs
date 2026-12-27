import * as T from '../assets/vendor/three/three.module.min.js';
import {canopyPlacements} from './grass-canopy.mjs';
import {coverHash,coverContains} from './combat-cover-placement.mjs';
import {CANOPY_GRASS_DEFAULTS} from './grass-presets.mjs';
import {surfaceAt} from './wall-surfaces.mjs?v=R238C274';
import {tintBlades} from './exploration-turf.mjs';
import blade from './exploration-blade.mjs';

// Combat units are 1.5 world units per exploration square. Keep the pattern
// anchored to authored coordinates even as the party moves the combat origin.
export function grassRoots(map,x,z){
 const span=1.5;
 if(!'.D'.includes(map.grid[z]?.[x]||'#'))return [];
 const surface=p=>{const s=surfaceAt(map,p);return s.ground==='grass'&&s.environment==='outdoor'};
 if(!surface({x,z})&&!map.quarterWalls?.length)return [];
 const points=[[-.5,-.5],[.5,-.5],[.5,.5],[-.5,.5]].map(([a,b])=>({x:(x+a)*span,y:(z+b)*span}));
 return canopyPlacements({points,grass:true,snowEligible:1,grassUnit:1,grassSquash:1},CANOPY_GRASS_DEFAULTS,coverHash,coverContains)
 .filter(p=>surface({x:p.x/span,z:p.y/span}));
}
function geometry(){
 const g=new T.BufferGeometry();
 for(const k of ['position','normal','uv'])g.setAttribute(k,new T.Float32BufferAttribute(blade[k],k==='uv'?2:3));
 g.setIndex(blade.index);
 const colors=[];
 for(let j=1;j<blade.uv.length;j+=2){
  const t=blade.uv[j],v=.84+.32*t*t*(3-2*t);
  colors.push(v,v,v);
 }
 g.setAttribute('color',new T.Float32BufferAttribute(colors,3));
 return g;
}
// At distance keep all four blades per tuft but span each base to its
// tip in one triangle. Instances, colour, coverage and wind stay intact.
export function grassDistance(scene,camera){
 const grass=scene.children.filter(o=>o.userData.turf);
 if(!grass.length)return null;
 const detailed=grass[0].geometry,coarse=detailed.clone();
 coarse.setIndex([0,1,10,11,12,21,22,23,32,33,34,43]);
 for(const o of grass)o.computeBoundingSphere();
 return ()=>{
  for(const o of grass){
   const distance=camera.position.distanceTo(o.boundingSphere.center)-o.boundingSphere.radius;
   if(distance>43)o.geometry=coarse;
   else if(distance<39)o.geometry=detailed;
  }
 };
}
export function placeGrass(scene,map,cell,visible,turf){
 const groups=new Map(),scale=cell/1.5;
 for(let z=0;z<map.height;z++)for(let x=0;x<map.width;x++){
  if(!visible({x,z}))continue;
  const roots=grassRoots(map,x,z);
  if(!roots.length)continue;
  const key=Math.floor(x/4)+','+Math.floor(z/4);
  if(!groups.has(key))groups.set(key,[]);
  groups.get(key).push(...roots);
 }
 if(!groups.size)return 0;
 const g=geometry(),clock={value:0};
 const material=new T.MeshLambertMaterial({vertexColors:true,side:T.DoubleSide});
 material.onBeforeCompile=shader=>{
  if(turf?.turfUniforms)tintBlades(shader,turf.turfUniforms);
  shader.uniforms.breeze=clock;
  shader.vertexShader='uniform float breeze;\n'+shader.vertexShader.replace('#include <project_vertex>',`
   vec4 tuft=instanceMatrix*vec4(transformed,1.);
   float gust=sin(breeze*.8+tuft.x*.0045+tuft.z*.0035)*.6+sin(breeze*1.7+tuft.x*.0155-tuft.z*.006)*.25;
   tuft.xz+=vec2(.075,.035)*gust*pow(max(position.y*.45/.72,0.),2.);
   vec4 mvPosition=modelViewMatrix*tuft;
   gl_Position=projectionMatrix*mvPosition;`);
 };
 let count=0;
 for(const roots of groups.values()){
  const batch=new T.InstancedMesh(g,material,roots.length);
  batch.userData.turf=true;batch.receiveShadow=true;
  batch.onBeforeRender=()=>{clock.value=performance.now()*.001};
  const m=new T.Matrix4(),size=new T.Vector3(),shade=new T.Color();
  roots.forEach(({x,y,field,seed},i)=>{
   const w=(.28+seed*.12)*scale,h=.22*.45*(.65+.7*field)*scale;
   m.makeRotationY(seed*Math.PI*2).scale(size.set(w,h,w)).setPosition(x*scale,0,y*scale);
   batch.setMatrixAt(i,m);
   shade.setRGB(.27+.13*field,.36+.14*field,.10+.06*field,T.SRGBColorSpace);
   shade.lerp(dry,Math.min(1,Math.max(0,(seed-.6)/.3))*.328);
   batch.setColorAt(i,shade);
  });
  scene.add(batch);count+=roots.length;
 }
 return count;
}
const dry=new T.Color(.48,.42,.21).convertSRGBToLinear();

// Godot MultiMesh expects three rows of four floats followed by linear RGB+A.
export function turfBuffer(mesh,state,cell){
 const a=mesh.instanceMatrix.array,c=mesh.instanceColor.array,out=new Float32Array(mesh.count*16);
 for(let j=0;j<mesh.count;j++){
  const i=j*16;
  for(let row=0;row<3;row++)for(let col=0;col<4;col++)out[i+row*4+col]=a[i+col*4+row];
  out[i+3]-=state.x*cell;out[i+11]-=state.z*cell;
  // Compensate for the building storey correction on the view parent.
  out[i+5]*=(1.5/3)/((1.5/3.048)*2.353889/3.5);
  out[i+12]=c[3*j];out[i+13]=c[3*j+1];out[i+14]=c[3*j+2];out[i+15]=1;
 }
 return out;
}
