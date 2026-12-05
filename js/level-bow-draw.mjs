import {findHumanoidBone} from './humanoid-rig.mjs';
// Authoring-time correction; playback remains ordinary baked bone tracks.
export function levelBowDraw(T,clip,model,timing){
 const arm=findHumanoidBone(model,'rightUpperArm'),elbow=findHumanoidBone(model,'rightForeArm'),hand=findHumanoidBone(model,'rightHand'),bow=findHumanoidBone(model,'leftHand'),nock=findHumanoidBone(model,'rightIndex1')||hand;
 if(!arm||!elbow||!hand||!bow)return clip;
 const saved=[];model.traverse(o=>saved.push([o,o.position.clone(),o.quaternion.clone(),o.scale.clone()]));
 const mixer=new T.AnimationMixer(model),action=mixer.clipAction(clip);action.setLoop(T.LoopOnce,1);action.clampWhenFinished=true;action.play();
 const count=Math.ceil(clip.duration*60),times=Array.from({length:count+1},(_,i)=>i*clip.duration/count),values=new Map([arm,elbow,hand].map(b=>[b,[]]));
 const smooth=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x);};
 try{for(const t of times){mixer.setTime(t);model.updateWorldMatrix(true,true);
  const weight=smooth((t-timing.draw)/.8)*(1-smooth((t-timing.release)/.2));
  if(weight>0){
   const rotation=hand.getWorldQuaternion(new T.Quaternion()),hp=hand.getWorldPosition(new T.Vector3()),np=nock.getWorldPosition(new T.Vector3()),bp=bow.getWorldPosition(new T.Vector3());
   const target=hp.clone();target.y+=(bp.y-np.y)*weight;
   for(let iteration=0;iteration<12;iteration++)for(const joint of [elbow,arm]){
    const origin=joint.getWorldPosition(new T.Vector3()),from=hand.getWorldPosition(new T.Vector3()).sub(origin),to=target.clone().sub(origin);if(from.lengthSq()<1e-12||to.lengthSq()<1e-12)continue;
    const delta=new T.Quaternion().setFromUnitVectors(from.normalize(),to.normalize()),world=joint.getWorldQuaternion(new T.Quaternion()).premultiply(delta);
    joint.quaternion.copy(joint.parent.getWorldQuaternion(new T.Quaternion()).invert().multiply(world));joint.updateWorldMatrix(false,true);
   }
   hand.quaternion.copy(hand.parent.getWorldQuaternion(new T.Quaternion()).invert().multiply(rotation));hand.updateWorldMatrix(false,true);
  }
  for(const [bone,v]of values)v.push(...bone.quaternion.toArray());
 }
 const out=clip.clone();for(const [bone,v]of values){const name=bone.name+'.quaternion',track=new T.QuaternionKeyframeTrack(name,times,v),index=out.tracks.findIndex(t=>t.name===name);if(index<0)out.tracks.push(track);else out.tracks[index]=track;}return out;
 }finally{mixer.stopAllAction();mixer.uncacheRoot(model);for(const [o,p,q,s]of saved){o.position.copy(p);o.quaternion.copy(q);o.scale.copy(s);}model.updateWorldMatrix(true,true);}
}
