import fs from 'node:fs/promises';
import path from 'node:path';
import {registerHooks} from 'node:module';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {assignedFlailRows} from '../js/workshop-animation-context.mjs';
import {resolveAssignment} from '../js/mob-workshop-core.mjs';
import {flailSignature} from '../js/flail-bake-signature.mjs';
import {normalizeFlailTuning} from '../js/flail-tuning.mjs';
import {createFlailBodyContacts} from '../js/flail-contact.mjs';
import {bakeFlailLoop} from '../js/flail-loop.mjs';
import {applyModelUpAxis} from '../js/workshop-model-axis.mjs';
import {isWorkshopLocomotionClip,removeWorkshopRootTravel} from '../js/workshop-grounding.mjs';
import {prepareEquipment} from './godot-equipment-bridge.mjs';
// Headless adapter of workshop-flail.mjs generate(): same rows, signatures,
// physical-world socket samples, contacts, loop/recovery rules and record schema.
export async function bakeWorkshopFlail({repo,draft,bytes,out}){
 if(draft.equipment.main!=='flail')throw Error('Equip a flail on the model first.');
 registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
 const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
 const {clone}=await import('../assets/vendor/three/addons/utils/SkeletonUtils.js');
 const model=(await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'')).scene;
 const holder=new THREE.Group();holder.add(model);applyModelUpAxis(THREE,holder,draft.modelUpAxis||'Y');holder.updateMatrixWorld(true);
 const height=new THREE.Box3().setFromObject(model,true).getSize(new THREE.Vector3()).y;
 const bindBounds=new THREE.Box3().setFromObject(model,true);
 await fs.mkdir(out,{recursive:true});
 const equipment=await prepareEquipment({repo,out,THREE,GLTFLoader,model,draft,bindBounds});
 holder.scale.setScalar(draft.height/height);holder.updateMatrixWorld(true);holder.position.y=-new THREE.Box3().setFromObject(model,true).min.y;holder.updateMatrixWorld(true);
 const sourceSocket=equipment.sockets().main;if(!sourceSocket)throw Error('Flail hand socket missing');
 sourceSocket.name='WorkshopFlailBakeSocket';
 const tuning=normalizeFlailTuning(draft.flailPhysics?.tuning),physics=structuredClone(draft.flailPhysics||{version:1,bakes:{}});physics.tuning=tuning;
 const rows=assignedFlailRows(draft,resolveAssignment);
 for(const row of rows){
  const signature=await flailSignature(draft,row,tuning,draft.equipment.grips.main);
  if(physics.bakes[row.id]?.signature===signature)continue;
  const root=clone(model),parent=new THREE.Group();parent.matrix.copy(holder.matrixWorld);parent.matrixAutoUpdate=false;parent.add(root);
  const socket=root.getObjectByName(sourceSocket.name),mixer=new THREE.AnimationMixer(root);
  let clip=THREE.AnimationClip.parse(row.clip.data);
  if(isWorkshopLocomotionClip(draft,row.clip))clip=removeWorkshopRootTravel(clip,root,{locomotion:true});
  const action=mixer.clipAction(clip);action.setLoop(THREE.LoopOnce,1);action.clampWhenFinished=true;action.play();
  const a=row.assignment,seconds=a.mode==='pose'?1:Math.max(1/60,(a.end-a.start)/a.speed);
  if(seconds>120)throw Error('Flail bake supports clips up to 120 seconds.');
  const looping=!!a.loop&&a.mode!=='pose';
  const poseAt=time=>{action.time=a.mode==='pose'?a.start:a.start+Math.min(a.end-a.start-.000001,(looping?time%seconds:Math.min(time,seconds))*a.speed);mixer.update(0);parent.updateMatrixWorld(true);return {hand:socket.localToWorld(new THREE.Vector3(0,-.08,0)).toArray(),tip:socket.localToWorld(new THREE.Vector3(0,.47,0)).toArray()};};
  const contacts=createFlailBodyContacts(THREE,root,{height:draft.height,radiusScales:normalizeFlailTuning(draft.flailPhysics?.tuning).bodyScales});parent.updateMatrixWorld(true);
  const baked=bakeFlailLoop({groundY:0,ballRadius:tuning.radius*Math.abs(socket.getWorldScale(new THREE.Vector3()).x),collidersAt:()=>contacts(),length:tuning.length,mass:tuning.mass,damping:tuning.damping,fps:60,poseAt,seconds,loop:looping,recover:!looping&&['one-handed-swing','one-handed-shield','hit'].includes(row.slot)});
  if(baked.frames.length<2)throw Error('Animation is too short to bake');
  physics.bakes[row.id]={signature,clipId:row.clip.id,assignment:structuredClone(a),fps:60,space:'workshop-world-metres',frames:baked.frames,reviewRequired:true};
  mixer.stopAllAction();mixer.uncacheRoot(root);
 }
 equipment.dispose();return physics;
}
