import {isMoveSlot} from './workshop-action-slots.mjs';
import {semanticBoneMap} from './humanoid-rig.mjs';
import {createGiantCorpseSettler} from './giant-corpse-settle.mjs';

// Metadata covers newly imported clips; names keep older saved drafts compatible.
export function isWorkshopLocomotionClip(draft,clip){
 return !!clip&&(clip.actionProfiles?.includes('move')||Object.keys(draft.assignments||{}).filter(isMoveSlot).some(slot=>draft.assignments?.[slot]?.some(a=>a.clipId===clip.id))||/\b(walk(?:ing)?|run(?:ning)?)\b/i.test(clip.name||''));
}

// Root travel belongs to combat movement. Preserve authored limb translations.
export function removeWorkshopRootTravel(clip, model, {locomotion=false}={}) {
 const roots=new Set([model.uuid]);
 model.traverse(node=>{if(node.isBone&&!node.parent?.isBone)roots.add(node.uuid);});
 for(const track of clip.tracks){
  if(!track.name.endsWith('.position')||!roots.has(track.name.slice(0,-9)))continue;
  for(let i=0;i<track.values.length;i+=3){track.values[i]=track.values[0];track.values[i+2]=track.values[2];}
 }
 // CC5 stores locomotion beneath a separate root. Remove cycle drift only.
 if(locomotion){
  const hips=semanticBoneMap(model).get('hips');
  const track=hips&&clip.tracks.find(t=>t.name===hips.uuid+'.position');
  if(track&&track.times.length>1&&hips.parent){
   hips.parent.updateWorldMatrix(true,false);
   const matrix=hips.parent.matrixWorld,inverse=matrix.clone().invert(),first=model.position.clone().fromArray(track.values,0).applyMatrix4(matrix),last=model.position.clone().fromArray(track.values,track.values.length-3).applyMatrix4(matrix);
   const drift=last.sub(first);drift.y=0;
   const local=first.clone().add(drift).applyMatrix4(inverse).sub(first.clone().applyMatrix4(inverse));
   const begin=track.times[0],duration=track.times[track.times.length-1]-begin;
   if(duration>0)for(let i=0;i<track.times.length;i++){const t=(track.times[i]-begin)/duration;track.values[i*3]-=local.x*t;track.values[i*3+1]-=local.y*t;track.values[i*3+2]-=local.z*t;}
  }
 }
 return clip;
}

export function createWorkshopGrounding(THREE,model,group){
 const settleGiant=createGiantCorpseSettler(THREE,model);
 const bones=semanticBoneMap(model);
 const contacts=['leftFoot','rightFoot','leftToe','rightToe'].map(key=>bones.get(key)).filter(Boolean);
 const base=model.position.clone(),point=new THREE.Vector3();
 group.updateMatrixWorld(true);
 const lowest=()=>Math.min(...contacts.map(bone=>bone.getWorldPosition(point).y));
 const ground=contacts.length>=2?lowest():null;
 // Measure the animated body, not attached weapons, for lying poses.
 const body=[];model.traverse(node=>{if(node.isSkinnedMesh)body.push(node);});
 const floorPoint=new THREE.Vector3();
 function bodyFloor(){
  group.updateMatrixWorld(true);let min=Infinity;
  for(const mesh of body){mesh.skeleton.update();const positions=mesh.geometry.attributes.position;for(let i=0;i<positions.count;i++){mesh.getVertexPosition(i,floorPoint).applyMatrix4(mesh.matrixWorld);min=Math.min(min,floorPoint.y);}}
  return min;
 }
 const restFloor=bodyFloor();
 const restHeight=new THREE.Box3().setFromObject(model,true).getSize(new THREE.Vector3()).y;
 const restContact=Number.isFinite(restFloor)?group.worldToLocal(new THREE.Vector3(0,restFloor,0)):null;
 function shift(delta){
  if(!Number.isFinite(delta))return;
  const parent=model.parent,origin=parent.worldToLocal(new THREE.Vector3());
  model.position.add(parent.worldToLocal(new THREE.Vector3(0,delta,0)).sub(origin));
  group.updateMatrixWorld(true);
 }
 return {
  reset(){model.position.copy(base);},
  applyCorpse(settle=0,profile=null){const support=settle>0&&profile==='back'?{floor:bodyFloor(),height:restHeight}:null;settleGiant(settle,profile,support);if(restContact){group.updateMatrixWorld(true);shift(group.localToWorld(restContact.clone()).y-bodyFloor());}},
  apply(){
   if(ground===null)return;
   group.updateMatrixWorld(true);
   const delta=ground-lowest(),parent=model.parent;
   const origin=parent.worldToLocal(new THREE.Vector3());
   const offset=parent.worldToLocal(new THREE.Vector3(0,delta,0)).sub(origin);
   model.position.add(offset);group.updateMatrixWorld(true);
  }
 };
}

