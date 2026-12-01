import {findHumanoidBone} from './humanoid-rig.mjs';
export function rangedAimWeight(entity,now){
 const aim=entity?.rangedAim;
 if(!aim||!entity.alive||!['small','medium'].includes(String(entity.sizeCategory).toLowerCase())||!['windup','attack'].includes(entity.poseName))return 0;
 const duration=Math.max(1,aim.releaseAt-aim.started),start=aim.started+Math.min(620,duration*.3),end=Math.min(aim.releaseAt,start+800);
 const p=now<=aim.releaseAt?Math.max(0,Math.min(1,(now-start)/Math.max(1,end-start))):Math.max(0,1-(now-aim.releaseAt)/300);
 return p*p*(3-2*p);
}
export function createRangedAim(THREE,model){
 const bones=['spine','chest'].map(r=>findHumanoidBone(model,r)).filter(Boolean),saved=[];
 const left=findHumanoidBone(model,'leftHand'),right=findHumanoidBone(model,'rightIndex1')||findHumanoidBone(model,'rightHand');
 const up=new THREE.Vector3(0,1,0),forward=new THREE.Vector3(),axis=new THREE.Vector3(),q=new THREE.Quaternion(),parent=new THREE.Quaternion(),world=new THREE.Quaternion();
 function restore(){for(const [bone,rotation] of saved)bone.quaternion.copy(rotation);saved.length=0;}
 function apply(entity,now,slot){
  const weight=rangedAimWeight(entity,now);if(!weight||!['bow','direct-fire','sling'].includes(slot)||!bones.length)return;
  model.updateWorldMatrix(true,true);
  if(slot==='bow'&&left&&right)forward.copy(left.getWorldPosition(new THREE.Vector3())).sub(right.getWorldPosition(new THREE.Vector3()));
  else forward.set(0,0,1).transformDirection(model.matrixWorld);
  forward.y=0;if(forward.lengthSq()<1e-10)return;forward.normalize();axis.crossVectors(forward,up).normalize();
  const angle=Math.max(-Math.PI/6,Math.min(Math.PI/6,entity.rangedAim.angle))*weight;
  for(const bone of bones){
   saved.push([bone,bone.quaternion.clone()]);bone.getWorldQuaternion(world);bone.parent.getWorldQuaternion(parent);
   q.setFromAxisAngle(axis,angle/bones.length);bone.quaternion.copy(parent.invert().multiply(q.multiply(world)));bone.updateWorldMatrix(false,true);
  }
 }
 return {restore,apply};
}
