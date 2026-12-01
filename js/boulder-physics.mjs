import R from '../assets/vendor/rapier/rapier-0.17.3.mjs';
import * as T from '../assets/vendor/three/three.module.min.js';
let ready;
export async function prepareBoulderPhysics(){await (ready??=R.init());}
// Extra apex height above the higher endpoint, with smooth transitions in metres.
export function boulderLoft(distanceHexes,multiplier=1){
 const knots=[[0,0],[1,0],[2,.2],[3,.3],[4,.7],[5,1],[7,2],[8,2.5],[10,4]];
 const d=Math.max(0,Math.min(10,distanceHexes)),scale=Math.max(0,Math.min(2,multiplier));
 for(let i=1;i<knots.length;i++){const [x,y]=knots[i],[a,b]=knots[i-1];if(d<=x){const t=(d-a)/(x-a),s=t*t*(3-2*t);return (b+(y-b)*s)*scale;}}
 return 4*scale;
}
export function boulderLaunch(start,target,{arcMode='auto',seconds=3,loft=1}={}){
 const gravity=9.81,ground=target.y??.45,distance=Math.hypot(target.x-start.x,target.z-start.z);
 let time=seconds,vy;
 if(arcMode==='auto'){
  const apex=Math.max(start.y,ground)+boulderLoft(distance/3.048,loft);
  vy=Math.sqrt(2*gravity*Math.max(0,apex-start.y));
  time=Math.max(.05,vy/gravity+Math.sqrt(2*Math.max(0,apex-ground)/gravity));
 }else{time=Math.max(.05,seconds);vy=(ground-start.y)/time+gravity*time/2;}
 return {seconds:time,distanceHexes:distance/3.048,apex:start.y+Math.max(0,vy)**2/(2*gravity),velocity:{x:(target.x-start.x)/time,y:vy,z:(target.z-start.z)/time}};
}
// A bounded, fixed-step simulation. Tactical targeting remains outside this module.
export function simulateBoulder({points,start,rotation,target,seconds=3,arcMode='manual',loft=1,spin=2,friction=.8,bounce=.12,maxRoll=6.096,angularVelocity=null,obstacles=[]}){
 const world=new R.World({x:0,y:-9.81,z:0});world.timestep=1/120;
 try{
 world.createCollider(R.ColliderDesc.cuboid(100,.25,100).setTranslation(target.x,-.25,target.z).setFriction(friction).setRestitution(bounce));
 const blocks=obstacles.map(o=>world.createCollider(R.ColliderDesc.cuboid(o.half.x,o.half.y,o.half.z).setTranslation(o.x,o.half.y,o.z)));
 const body=world.createRigidBody(R.RigidBodyDesc.dynamic().setTranslation(start.x,start.y,start.z).setRotation(rotation).setCcdEnabled(true).setLinearDamping(0).setAngularDamping(.12));
 const shape=R.ColliderDesc.convexHull(new Float32Array(points));if(!shape)throw Error('Invalid boulder collision hull');
 const collider=world.createCollider(shape.setDensity(2500).setFriction(friction).setRestitution(bounce),body);
 const direction=new T.Vector3(target.x-start.x,0,target.z-start.z).normalize();
 const launch=boulderLaunch(start,target,{arcMode,seconds,loft});body.setLinvel(launch.velocity,true);
 body.setAngvel({x:direction.z*spin+(angularVelocity?.x||0)*.25,y:(angularVelocity?.y||0)*.25,z:-direction.x*spin+(angularVelocity?.z||0)*.25},true);
 const frames=[{p:{...start},q:{...rotation},contact:false}];let contactAt=null,blocked=false,braked=false;
 for(let i=0;i<1800;i++){
  world.step();const p=body.translation();let touching=false;
  world.contactPairsWith(collider,c=>{touching=true;if(blocks.some(b=>b.handle===c.handle))blocked=true;});
  if(touching&&contactAt===null){contactAt=(i+1)/120;body.setLinearDamping(1.2);body.setAngularDamping(.8);}
  if(contactAt!==null){
   const distance=Math.hypot(p.x-target.x,p.z-target.z),v=body.linvel();
   if(!braked&&(blocked||distance>=maxRoll-.4)){braked=true;body.setLinvel({x:0,y:Math.min(0,v.y),z:0},true);body.setLinearDamping(8);body.setAngularDamping(4);}
  }
  frames.push({p:{...body.translation()},q:{...body.rotation()},contact:contactAt!==null});
  if(contactAt!==null&&body.isSleeping())break;
 }
 return {frames,launch,dt:1/120,contactAt,blocked,duration:(frames.length-1)/120};
 }finally{world.free();}
}
export function sampleBoulder(sim,time){const f=Math.min(sim.frames.length-1,Math.max(0,time/sim.dt)),i=Math.floor(f),a=sim.frames[i],b=sim.frames[Math.min(i+1,sim.frames.length-1)],t=f-i;return {p:new T.Vector3(a.p.x,a.p.y,a.p.z).lerp(new T.Vector3(b.p.x,b.p.y,b.p.z),t),q:new T.Quaternion(a.q.x,a.q.y,a.q.z,a.q.w).slerp(new T.Quaternion(b.q.x,b.q.y,b.q.z,b.q.w),t),contact:a.contact};}
