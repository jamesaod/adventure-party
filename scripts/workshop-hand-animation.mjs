import {createHandPose,normalizeHandPose} from '../js/mob-workshop-hand-pose.mjs';
// Right-multiply each authored quaternion by the same local correction used by
// the browser after mixer evaluation. This commutes with quaternion interpolation.
export function correctHandClip(THREE,model,clip,value){
 const pose=normalizeHandPose(value);
 if([...pose.wrist,...pose.curl,pose.opposition].every(v=>v===0))return clip;
 const before=new Map();model.traverse(n=>{if(n.isBone)before.set(n,{q:n.quaternion.clone()});});
 const controller=createHandPose(THREE);controller.bind(model);controller.apply(pose);
 const deltas=[];for(const [bone,b] of before){const delta=b.q.clone().invert().multiply(bone.quaternion);if(Math.abs(delta.w)<1-1e-12)deltas.push({bone,base:b.q,delta});}
 controller.restore();model.updateMatrixWorld(true);
 for(const {bone,base,delta} of deltas){
  const track=clip.tracks.find(t=>t.name===bone.name+'.quaternion');
  if(track){for(let i=0;i<track.values.length;i+=4)new THREE.Quaternion().fromArray(track.values,i).multiply(delta).normalize().toArray(track.values,i);}
  else {const q=base.clone().multiply(delta).toArray();clip.tracks.push(new THREE.QuaternionKeyframeTrack(bone.name+'.quaternion',[0,Math.max(.001,clip.duration)],[...q,...q]));}
 }
 return clip;
}
