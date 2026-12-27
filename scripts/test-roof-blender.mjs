import {readFileSync} from 'node:fs';
import {upperFloors} from '../js/house-upper.mjs';
for(const ref of JSON.parse(readFileSync('.local/roof-ref.json'))){
 const p=upperFloors({width:ref.w/2,depth:ref.d/2,x:7,z:4}).roof;
 if(Math.abs(ref.ridge-p.ridge)>.0001||ref.windows.length!==p.windows.length||
    !ref.windows.every(w=>p.windows.some(v=>v.every((a,i)=>Math.abs(a-w[i])<.0001))))throw Error('Attic mismatch');
 for(const part of [...p.parts,...p.faces])if(!part.every(Number.isFinite))throw Error('Invalid geometry');
 const bounds=[0,0,0];
 for(const [tone,x,y,z,w,d,h,yaw,angle] of p.parts){
  if(tone<13)continue;
  for(const sign of [-1,1])for(const side of [-1,1])for(const end of [-1,1]){
   const u=(sign*w*Math.cos(angle)-end*h*Math.sin(angle))/2,v=side*d/2;
   const pt=[x+Math.cos(yaw)*u+Math.sin(yaw)*v,y-Math.sin(yaw)*u+Math.cos(yaw)*v,z+(sign*w*Math.sin(angle)+end*h*Math.cos(angle))/2];
   pt.forEach((a,k)=>bounds[k]=Math.max(bounds[k],Math.abs(a)));
  }
 }
 const error=bounds.map((b,i)=>Math.abs(b-ref.bounds[i]));
 console.log('tile extent differences',error);
 if(error.some(e=>e>.15))throw Error('Roof envelope differs by more than 0.15 source units');
 console.log('PASS',ref.w,ref.d,p.ridge,p.windows.length,'window centers');
}
