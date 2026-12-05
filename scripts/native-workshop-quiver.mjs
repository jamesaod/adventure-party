import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {registerHooks} from 'node:module';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {prepareEquipment} from './godot-equipment-bridge.mjs';
import {applyModelUpAxis} from '../js/workshop-model-axis.mjs';
import {atPickupPose} from '../js/workshop-arrow-preview.mjs';
import {bowPickupTime,bowArrowStateAt} from '../js/equipment-visual-states.mjs';
import {createHandPose} from '../js/mob-workshop-hand-pose.mjs';
import {normalizeQuiverArrows} from '../js/quiver-arrow-settings.mjs';
export async function calibrateWorkshopQuiver({repo,draft,bytes,out,assignment,preview=false}){
 const time=bowPickupTime(assignment);if(time==null)throw Error('Choose a Bow animation with time before String Draw.');
 const source=draft.clips.find(c=>c.id===assignment.clipId);if(!source)throw Error('Bow source clip missing');
 registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
 const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
 const parse=async b=>(await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength),'')).scene;
 const model=await parse(bytes),holder=new THREE.Group();holder.add(model);applyModelUpAxis(THREE,holder,draft.modelUpAxis||'Y');holder.updateMatrixWorld(true);
 const bounds=new THREE.Box3().setFromObject(model,true),height=bounds.getSize(new THREE.Vector3()).y;
 await fs.mkdir(out,{recursive:true});const equipment=await prepareEquipment({repo,out,THREE,GLTFLoader,model,draft,bindBounds:bounds});
 holder.scale.setScalar(draft.height/height);holder.updateMatrixWorld(true);holder.position.y=-new THREE.Box3().setFromObject(model,true).min.y;holder.updateMatrixWorld(true);
 const attachments=equipment.attachments(),pickup=attachments.main?.getArrowPickup?.();if(!pickup)throw Error('Equip a bow with arrow pickup support.');
 const socket=attachments.back?.arrowSocket;
 if(!socket&&draft.equipment.back!=='auto')throw Error('Select Auto or a quiver Back item.');
 const asset=socket?null:await parse(await fs.readFile(path.join(repo,'assets/models/weapons/low-poly-medieval/quiver.glb')));
 const handPose=createHandPose(THREE);handPose.bind(model);
 let result;
 atPickupPose({THREE,model,clip:THREE.AnimationClip.parse(source.data),time,handPose,handSettings:draft.equipment.primaryHandPose,main:{restoreConstraints(){},applyConstraints(){}}},()=>{
  pickup.calibrate(asset,{arrowSocket:socket,bundleSettings:normalizeQuiverArrows(draft.equipment.grips.back?.arrows)});
  let bone=pickup.root.parent;while(bone&&!bone.isBone)bone=bone.parent;if(!bone)throw Error('Quiver calibration has no parent bone');
  model.updateMatrixWorld(true);result={bone:bone.name,matrix:bone.matrixWorld.clone().invert().multiply(pickup.root.matrixWorld).toArray(),pickup:time,arrows:normalizeQuiverArrows(draft.equipment.grips.back?.arrows)};
 });
 if(preview){
  // Sample the actual original bow/pickup managers, including carry, draw,
  // spare visibility and bundle offsets. Native rendering consumes these poses.
  const clip=THREE.AnimationClip.parse(source.data),duration=clip.duration;
  if(!Number.isFinite(duration)||duration>120)throw Error('Bow preview supports clips up to 120 seconds.');
  const mixer=new THREE.AnimationMixer(model),action=mixer.clipAction(clip);
  action.setLoop(THREE.LoopOnce,1);action.clampWhenFinished=true;action.play();
  const selected=model.getObjectByName('DrawnBowArrow');
  const strings=[];let bow;model.traverse(n=>{if(n.name==='ProceduralBowString')strings.push(n);if(n.userData.bowStringAnchors)bow=n;});
  result.frames=[];result.fps=60;result.duration=duration;
  if(asset){
   const body=await fs.readFile(path.join(repo,'assets/models/weapons/low-poly-medieval/quiver.glb'));
   const file=path.join(out,'quiver.glb');await fs.writeFile(file,body);
   result.body={file,sha256:createHash('sha256').update(body).digest('hex')};
  }
  for(let i=0;i<=Math.ceil(duration*60);i++){
   const t=Math.min(duration,i/60);handPose.restore();mixer.setTime(t);handPose.apply(draft.equipment.primaryHandPose);model.updateMatrixWorld(true);
   attachments.main.setBowState(bowArrowStateAt(assignment,t));model.updateMatrixWorld(true);
   result.frames.push({t,strings:strings.map(n=>n.matrixWorld.toArray()),bend:bow?.morphTargetInfluences?.[bow.morphTargetDictionary?.Draw??0]||0,arrow:selected?.visible?selected.matrixWorld.toArray():null,
    spares:pickup.bundle.children.filter(n=>n.visible).map(n=>n.matrixWorld.toArray()),
    marker:pickup.bundle.matrixWorld.toArray(),root:pickup.root.matrixWorld.toArray(),phase:bowArrowStateAt(assignment,t).phase,palm:attachments.main.socket.matrixWorld.toArray(),body:asset?.matrixWorld.toArray()||null});
  }
  handPose.restore();mixer.stopAllAction();mixer.uncacheRoot(model);
 }
 equipment.dispose();return result;
}
