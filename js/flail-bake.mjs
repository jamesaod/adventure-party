import {resolveFlailContacts} from './flail-contact.mjs?v=skin3';
// Deterministic offline bake. Metres, seconds, Y-up. No runtime physics.
export function handlePose(t,{duration=1.2,plane='horizontal'}={}){
 const smooth=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x)};
 const phase=smooth((t-.75)/duration),returning=smooth((t-(.75+duration+.5))/1.5);
 const angle=(-1.15+2.9*phase)*(1-returning)-1.15*returning;
 const hand=plane==='vertical'?[.2,1.5+.22*Math.sin(angle),.12]:[.38*Math.sin(angle),1.5,.38*Math.cos(angle)];
 const dir=plane==='vertical'?[0,Math.cos(angle),Math.sin(angle)]:[Math.sin(angle)*.88,.48,Math.cos(angle)*.88];
 return {hand,tip:hand.map((v,i)=>v+.55*dir[i])};
}
export function bakeFlail({length=.5,mass=1.5,damping=1,duration=1.2,plane='horizontal',fps=120,poseAt=null,totalSeconds=null,recoveryStart=null,recoveryDuration=.65,groundY=null,ballRadius=.15,collidersAt=null}={}){
 if(!(length>0&&mass>0&&duration>0&&fps>0&&Number.isFinite(damping)&&damping>=0&&damping<=10))throw Error('Invalid bake settings');
 const settings={length,mass,damping,duration,plane,fps},dt=1/480,total=totalSeconds??(.75+duration+.5+1.5+5),frames=[];
 const pose=t=>poseAt?poseAt(t):handlePose(t,settings);
 let tip=pose(0).tip,ball=[tip[0],tip[1]-length,tip[2]],velocity=[0,0,0];
 const contact=(p,t)=>resolveFlailContacts(p,pose(t).tip,length,{groundY,ballRadius,capsules:collidersAt?.(t)||[]});
 ball=contact(ball,0).ball;
 const save=t=>{const p=pose(t);frames.push({t,hand:p.hand,tip:p.tip,ball:[...ball]})};save(0);
 const stride=Math.round(480/fps);
 for(let step=1;step<=Math.ceil(total*480);step++){
  const t=step*dt;tip=pose(t).tip;
  const old=[...ball];velocity[1]-=9.81*dt;
  ball=ball.map((v,i)=>v+velocity[i]*dt);
  const d=ball.map((v,i)=>v-tip[i]),dist=Math.hypot(...d);
  if(dist>length)ball=tip.map((v,i)=>v+d[i]*length/dist);
  const collision=contact(ball,t);ball=collision.ball;
  velocity=ball.map((v,i)=>(v-old[i])/dt*Math.exp(-(.9/mass)*damping*dt));
  for(const n of collision.normals){const inward=velocity.reduce((s,v,i)=>s+v*n[i],0);if(inward<0)velocity=velocity.map((v,i)=>v-inward*n[i]);}if(collision.normals.length)velocity=velocity.map(v=>v*.96);
  if(step%stride===0)save(t);
 }
 // Art-directed recovery is applied to recorded samples, leaving the attack simulation intact.
 if(recoveryStart!==null){
  if(!(Number.isFinite(recoveryStart)&&recoveryDuration>0))throw Error('Invalid recovery');
  for(const f of frames){const x=Math.max(0,Math.min(1,(f.t-recoveryStart)/recoveryDuration)),w=x*x*x*(x*(x*6-15)+10);if(w>0)f.ball=f.ball.map((v,i)=>v*(1-w)+(f.tip[i]-(i===1?length:0))*w);}
  settings.recovery={start:recoveryStart,duration:recoveryDuration};
 }
 if(groundY!==null||collidersAt){for(const frame of frames)frame.ball=contact(frame.ball,frame.t).ball;settings.contacts={version:1,groundY,ballRadius,body:!!collidersAt};}
 return {version:1,space:'rig-local-metres-y-up',settings,frames};
}
