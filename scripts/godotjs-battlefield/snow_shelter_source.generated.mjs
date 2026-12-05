// Generated from js/combat-snow-shelter.mjs. Do not hand-edit.
const size=1024,data=new Uint8Array(size*size),texture={needsUpdate:false};let revision=0;
const value={fromArray(b){[this.x,this.y,this.z,this.w]=b;}};const snowShelterUniforms={snowShelterBounds:{value}};
export function configureSnowShelter(trees,bounds,radius,squash=1){
 snowShelterUniforms.snowShelterBounds.value.fromArray(bounds);data.fill(255);
 const [left,top,w,h]=bounds;
 if(radius>0)for(const tree of trees){
  if(tree.snowShelter===false)continue;
  const baseReach=tree.radius>0?tree.radius:radius,reach=baseReach*(tree.irregular?1.22:1),ry=reach*squash;
  const x0=Math.max(0,Math.floor((tree.x-reach-left)/w*size)),x1=Math.min(size-1,Math.ceil((tree.x+reach-left)/w*size));
  const y0=Math.max(0,Math.floor((tree.y-ry-top)/h*size)),y1=Math.min(size-1,Math.ceil((tree.y+ry-top)/h*size));
  for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){
   const dx=left+(x+.5)*w/size-tree.x,dy=(top+(y+.5)*h/size-tree.y)/squash,angle=Math.atan2(dy,dx),phase=tree.x*.017+tree.y*.031;
   // Fixed broad lobes and finer breaks; calculated only when the field changes.
   const edge=tree.irregular?1+.12*Math.sin(angle*3+phase)+.065*Math.sin(angle*7-phase)+.025*Math.sin(angle*13+phase*2):1;
   const d=Math.hypot(dx,dy)/(baseReach*edge),core=tree.core??.12;
   const t=Math.max(0,Math.min(1,(d-core)/(1-core))),i=y*size+x;data[i]=Math.min(data[i],Math.round(255*t*t*(3-2*t)));
  }
 }
 texture.needsUpdate=true;revision++;
}
export function snowExposureAt(x,y){
 const b=snowShelterUniforms.snowShelterBounds.value,u=(x-b.x)/b.z,v=(y-b.y)/b.w;if(u<0||v<0||u>1||v>1)return 1;
 const px=u*size-.5,py=v*size-.5,ix=Math.floor(px),iy=Math.floor(py),fx=px-ix,fy=py-iy;
 const at=(x,y)=>data[Math.max(0,Math.min(size-1,y))*size+Math.max(0,Math.min(size-1,x))]/255;
 return (at(ix,iy)*(1-fx)+at(ix+1,iy)*fx)*(1-fy)+(at(ix,iy+1)*(1-fx)+at(ix+1,iy+1)*fx)*fy;
}
