import {bakeFlail} from './flail-bake.mjs?v=skin3';
import {resolveFlailContacts} from './flail-contact.mjs?v=skin3';
// Use one shared, uniformly sampled playback cycle in Workshop and combat.
export function bakeFlailLoop({seconds,poseAt,loop=false,recover=false,...settings}){
 const phase=t=>loop?((t%seconds)+seconds)%seconds:Math.min(t,seconds);
 const pose=t=>poseAt(phase(t));
 const baked=bakeFlail({...settings,poseAt:pose,totalSeconds:seconds*(loop?3:1)+1/(settings.fps||60)});
 const source=baked.frames,count=Math.max(2,Math.ceil(seconds*(settings.fps||60))),start=loop?seconds*2:0;
 let index=0;
 const frames=Array.from({length:count+1},(_,i)=>{
  const t=i*seconds/count,at=start+t;
  while(index<source.length-2&&source[index+1].t<at)index++;
  const a=source[index],b=source[index+1],w=Math.max(0,Math.min(1,(at-a.t)/(b.t-a.t)));
  const offset=a.ball.map((v,k)=>(v-a.tip[k])*(1-w)+(b.ball[k]-b.tip[k])*w);
  const p=pose(t);return {t,hand:p.hand,tip:p.tip,ball:p.tip.map((v,k)=>v+offset[k])};
 });
 const offset=f=>f.ball.map((v,k)=>v-f.tip[k]);
 const last=frames.at(-1),first=frames[0],dt=frames[1].t;
 const end=offset(last),previous=offset(frames.at(-2)),target=loop?offset(first):[0,-settings.length,0];
 const velocity=loop?offset(frames[1]).map((v,k)=>(-3*target[k]+4*v-offset(frames[2])[k])/(2*dt)):[0,0,0];
 const endVelocity=end.map((v,k)=>(3*v-4*previous[k]+offset(frames.at(-3))[k])/(2*dt));
 const width=Math.min(.3,seconds*.35);
 if(loop||recover)for(const f of frames){
  const u=Math.max(0,Math.min(1,(f.t-(seconds-width))/width));
  // Hermite correction is zero with zero slope at blend entry, and fixes
  // both displacement and velocity at the seam. Work in handle-relative space.
  const positionWeight=u*u*(3-2*u),velocityWeight=u*u*(u-1);
  f.ball=f.ball.map((v,k)=>v+positionWeight*(target[k]-end[k])+velocityWeight*width*(velocity[k]-endVelocity[k]));
 }
 for(const f of frames){pose(f.t);f.ball=resolveFlailContacts(f.ball,f.tip,settings.length,{groundY:settings.groundY,ballRadius:settings.ballRadius,capsules:settings.collidersAt?.(phase(f.t))||[]}).ball;}
 // Both endpoints have the same animated pose; use exactly the same feasible contact result.
 if(loop)last.ball=last.tip.map((v,k)=>v+first.ball[k]-first.tip[k]);
 return {...baked,frames};
}
