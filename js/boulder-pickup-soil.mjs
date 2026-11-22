import * as T from '../assets/vendor/three/three.module.min.js';
// Bounded pool using the original lab's brown soft-dust shader and falling grit.
export function createBoulderPickupSoil(group){
 const count=800,pool=Array.from({length:count},()=>({life:0})),positions=new Float32Array(count*3),fade=new Float32Array(count),sizes=new Float32Array(count);
 const geometry=new T.BufferGeometry();geometry.setAttribute('position',new T.BufferAttribute(positions,3));geometry.setAttribute('fade',new T.BufferAttribute(fade,1));geometry.setAttribute('size',new T.BufferAttribute(sizes,1));
 const material=new T.ShaderMaterial({transparent:true,depthWrite:false,vertexShader:'attribute float fade,size;varying float f;void main(){f=fade;vec4 p=modelViewMatrix*vec4(position,1.);gl_Position=projectionMatrix*p;gl_PointSize=clamp(size*600./max(1.,-p.z),1.,64.);}',fragmentShader:'varying float f;void main(){float r=length(gl_PointCoord-.5)*2.;if(r>1.)discard;gl_FragColor=vec4(.29,.17,.08,f*pow(1.-r,1.4));}'});
 const points=new T.Points(geometry,material);points.frustumCulled=false;points.visible=false;group.add(points);
 let previous=null,last=0,credit=0,cursor=0,finished=null;
 return {update(entity,mesh,scale,now){
  const rock=entity?.carriedBoulder,dt=last?Math.min(.05,Math.max(0,(now-last)/1000)):0;last=now;
  if(rock&&rock!==previous){for(const p of pool)p.life=0;previous=rock;finished=null;credit=0;}
  const lifting=rock&&entity.treeInteraction?.name==='PickUp_Kneeling';
  if(!lifting&&finished===null)finished=entity?.boulderPickupFinishedAt??now;
  if(lifting)finished=null;
  const taper=finished===null?1:Math.max(0,1-(now-finished)/500);
  if(rock&&mesh&&taper>0){
   const source=group.worldToLocal(mesh.getWorldPosition(new T.Vector3())),floor=rock.pickupSoilFloor??0;
   credit+=dt*320*taper;
   for(let n=Math.floor(credit);n>0;n--){credit--;const p=pool[cursor++%count],dust=Math.random()<.65;Object.assign(p,{life:1.4,maxLife:1.4,x:source.x+(Math.random()-.5)*scale,y:source.y-.25*scale,z:source.z+(Math.random()-.5)*scale,vx:(Math.random()-.5)*.7*scale,vy:-Math.random()*.5*scale,vz:(Math.random()-.5)*.7*scale,floor,dust});sizes[(cursor-1)%count]=(dust?.12+Math.random()*.2:.035)*scale;}
  }
  let active=0;
  pool.forEach((p,i)=>{if(p.life<=0){fade[i]=0;return;}p.life-=dt;p.vy-=dt*(p.dust?2.5:9.8)*scale;p.x+=p.vx*dt;p.z+=p.vz*dt;p.y=Math.max(p.floor+.01*scale,p.y+p.vy*dt);positions.set([p.x,p.y,p.z],i*3);fade[i]=Math.max(0,p.life/p.maxLife)*(p.dust?.65:1)*taper;if(fade[i]>0)active++;});
  points.visible=active>0;for(const a of Object.values(geometry.attributes))a.needsUpdate=true;
  if(entity)entity.boulderSoilDiagnostic={active,taper,lifting:!!lifting};
 }};
}
