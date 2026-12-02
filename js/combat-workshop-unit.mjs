import {shareBodyGeometryArrays} from './combat-body-arrays.mjs';
import {preparedAnimationArrays} from './combat-animation-arrays.mjs';
import {registerLiveAppearance} from './combat-live-memory.mjs';
import {loadBrowserFrameImage} from './combat-frame-handle.mjs';
import {createWorkshopTrackBinder} from './workshop-track-binding.mjs';
import {createRangedAim,rangedAimWeight} from './combat-ranged-aim.mjs';
import {isIdleSlot,isMoveSlot,canonicalWeaponProfile} from './workshop-action-slots.mjs';
import {prepareCombatFlail} from './combat-flail.mjs?v=death-settle468';
import {setModelAppearance} from './workshop-model-appearance.mjs';
import {giantSettleProgress} from './giant-corpse-settle.mjs';
import {savedFit} from './mob-workshop-fit-store.mjs?v=R238C306';
import {normalizeQuiverArrows} from './quiver-arrow-settings.mjs?v=R238C312';
import {loadWorkshopBackAttachment} from './studio-back-equipment.mjs?v=R238C312';
import {combatPerformance as perf} from './combat-performance.mjs';
import {appearanceCacheKey} from './mob-appearance.mjs?v=R238C204';
import {applyModelUpAxis} from './workshop-model-axis.mjs';
import {bowArrowStateAt,bowPickupTime} from './equipment-visual-states.mjs?v=R238C304';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {loadCombatModel} from './combat-model-source.mjs';
import {validateWorkshopUnit} from './workshop-unit-package.mjs?v=scored-ai1';
import {buildSceneGraph,configureCamera,normalizedFrame,mountCombatEquipment} from './combat-mob-renderer.mjs?v=natural-ac1';
import {restoreDirectMaterials,setDirectUnit} from './combat-direct-units.mjs?v=outline-reuse2';
import {createWorkshopAnimationSelector,workshopAttackTiming} from './workshop-animation-runtime.mjs?v=prepared-assignments464';
import {createHandPose} from './mob-workshop-hand-pose.mjs';
import {removeWorkshopRootTravel,createWorkshopGrounding,isWorkshopLocomotionClip} from './workshop-grounding.mjs';
import {HEX_FACINGS} from './studio-core.mjs';

export async function loadWorkshopCombatUnit(recipe,{onProgress,createFrameImage=loadBrowserFrameImage}={}){
 const pack=validateWorkshopUnit(recipe.renderSettings.workshopUnit),draft=pack.draft;
 onProgress?.({step:'Loading Workshop unit',reason:'Loading the published rig and authored clips directly; no sprite baking.'});
 const gltf=await loadCombatModel(new URL('../'+pack.model.file,import.meta.url),{sha256:pack.model.sha256}),model=gltf.scene;
 shareBodyGeometryArrays(model,{enabled:globalThis.adventurePartyShareBodyArrays!==false,label:draft.name+' / '+appearanceCacheKey(recipe)});
 setModelAppearance(model,draft.modelAppearance);
 const mixer=new THREE.AnimationMixer(model),actions=new Map(),bindTracks=createWorkshopTrackBinder(model);
 for(const source of draft.clips){
  const clip=THREE.AnimationClip.parse(source.data);
  bindTracks(clip);
  removeWorkshopRootTravel(clip,model,{locomotion:isWorkshopLocomotionClip(draft,source)});
  // No track-array mutation after this point; each mixer/action remains private.
  preparedAnimationArrays.share(clip);
  actions.set(source.id,mixer.clipAction(clip));
 }
 const oriented=new THREE.Group();oriented.add(model);applyModelUpAxis(THREE,oriented,draft.modelUpAxis||'Y');oriented.updateMatrixWorld(true);
 const local=structuredClone(recipe),group=buildSceneGraph(oriented,local),frame=normalizedFrame(local),camera=configureCamera(local,frame);
 // Refresh calibrated ancestors before measuring world-space body height.
 group.updateMatrixWorld(true);
 const treeMetresToModel=new THREE.Box3().setFromObject(model,true).getSize(new THREE.Vector3()).y/(recipe.renderSettings.heightInches*.0254);
 model.userData.workshopPhysicalEquipment=true;
 model.userData.workshopEquipmentMetresToWorld=treeMetresToModel;
 const equipment=await mountCombatEquipment(model,local);
 const hand=createHandPose(THREE);hand.bind(model);
 const rangedAim=createRangedAim(THREE,model);
 const flail=await prepareCombatFlail(THREE,{equipment,group,mixer,actions,draft,hand,metresToWorld:treeMetresToModel});
 const backId=draft.equipment.back??'auto';
 const backAttachment=await loadWorkshopBackAttachment(THREE,model,draft,item=>loadCombatModel(new URL('../'+item.file,import.meta.url)).then(g=>g.scene),{metresToWorld:treeMetresToModel});
 const bowAssignment=recipe.equipment?.poseProfileId==='bow'?draft.assignments.bow?.[0]:null;
 const pickupTime=bowPickupTime(bowAssignment),bundleSettings=normalizeQuiverArrows(savedFit(draft,'back')?.arrows);
 if(pickupTime!=null&&equipment.attachment?.calibrateArrowPickup&&(backId==='auto'||backAttachment?.arrowSocket)){
  const action=actions.get(bowAssignment.clipId);action.reset().setLoop(THREE.LoopOnce,1);action.clampWhenFinished=true;action.play();
  mixer.setTime(pickupTime);hand.apply(draft.equipment.primaryHandPose);group.updateMatrixWorld(true);
  if(backAttachment?.arrowSocket)equipment.attachment.calibrateArrowPickup(null,{arrowSocket:backAttachment.arrowSocket,bundleSettings});
  else{const quiver=await loadCombatModel(new URL('../assets/models/weapons/low-poly-medieval/quiver.glb',import.meta.url));equipment.attachment.calibrateArrowPickup(quiver.scene,{bundleSettings});}
  hand.restore();mixer.stopAllAction();group.updateMatrixWorld(true);
 }
 restoreDirectMaterials(group);
 let triangles=0;group.traverse(o=>{if(o.isMesh)triangles+=(o.geometry.index?.count||o.geometry.attributes.position.count)/3;});
 const grounding=createWorkshopGrounding(THREE,model,group);
 const treeHauler=recipe.renderSettings.treeHauler?await (await import('./tree-hauler-presentation.mjs')).prepareTreeHauler(model,group,mixer,actions,restoreDirectMaterials,draft,treeMetresToModel):null;
 const select=createWorkshopAnimationSelector(draft,{preparedAssignments:true,weaponProfile:recipe.equipment?.poseProfileId}),shared={key:null,entity:null};
 const weaponSlot=treeHauler?'two-handed-swing':recipe.renderSettings.equipment?.rightHand==='flail'?'flail':canonicalWeaponProfile(recipe.equipment?.poseProfileId)||'one-handed-swing';
 registerLiveAppearance(group,{label:draft.name+' / '+appearanceCacheKey(recipe),clips:[...actions.values()].map(action=>action.getClip())});
 const poses={},images={},sourceUrls={};
 const mapping={ready:'idle',windup:weaponSlot,attack:weaponSlot,falling:'death',prone:'death','casting-windup':'cast',cast:'aim-fire-spell'};
 // Dimensions-only handles preserve the existing renderer dispatch interface.
 // These contain no rendered model pixels: all visible geometry is drawn by GPU.
 const src='data:image/svg+xml,'+encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${frame.width}" height="${frame.height}"/>`);
 for(const [pose,slot] of Object.entries(mapping)){
  poses[pose]={frames:{}};
  const asset={group,camera,triangles,outlineAttachmentPilot:['wood-elf-archer','orc-warrior'].includes(pack.id),deduplicateMaterialBindings:pack.id==='wood-elf-archer',framePosePilot:['wood-elf-archer','wood-elf-mage','orc-warrior'].includes(pack.id),preparedPoseSafe:!treeHauler&&!flail,captureBoulder:treeHauler?((entity,projection)=>treeHauler.capture(entity,projection?{...projection,camera}:null)):undefined,workshopSample(entity,walkSeconds,now,arrowScale=1){
   let selected=treeHauler?.select(entity,now)||select(entity,slot,walkSeconds,now);
   treeHauler?.update(entity);
   const settle=selected.slot==='death'?giantSettleProgress(entity,now):0;
   const settling=selected.slot==='death'&&entity?.alive===false&&entity?.corpseDropInPlace&&settle<1;
   const aimKey=rangedAimWeight(entity,now)*(entity?.rangedAim?.angle||0);
   // The shared rig holds an identical authored idle pose across ordinary units.
   // Keep entity isolation for controllers that can depend on world/body state.
   const shareIdle=isIdleSlot(selected.slot)&&!selected.animating&&!treeHauler&&!flail&&aimKey===0;
   if(shared.settle!==settle||(!shareIdle&&shared.entity!==entity)||shared.aimKey!==aimKey||shared.gripSlot!==selected.slot||shared.held!==entity?.carriedTreeLog||shared.key!==selected.key||shared.ammo!==entity?.missileAmmoQuantity||shared.arrowScale!==arrowScale){
      perf.count('workshopPoseEvaluations');
    flail?.restore();rangedAim.restore();treeHauler?.restore();hand.restore();mixer.stopAllAction();grounding.reset();
    if(selected.assignment){const action=actions.get(selected.assignment.clipId);action.reset();action.setLoop(THREE.LoopOnce,1);action.clampWhenFinished=true;action.play();mixer.setTime(selected.time);}
    if(isMoveSlot(selected.slot)||selected.slot==='tree-action')grounding.apply();
    if(selected.slot==='death')grounding.applyCorpse(settle,(entity?.repositoryMobId==='hill-giant'||entity?.type==='mob:hill-giant')?'back':null);
    if(selected.slot!=='tree-action')hand.apply(draft.equipment.primaryHandPose);group.updateMatrixWorld(true);
    treeHauler?.constrain(entity,selected.slot);
    rangedAim.apply(entity,now,selected.slot);
    flail?.sample(selected,entity);
    equipment.attachment?.setBowState(bowArrowStateAt(selected.assignment,selected.time,entity?.missileAmmoQuantity),arrowScale);
    shared.settle=settle;shared.aimKey=aimKey;shared.gripSlot=selected.slot;shared.held=entity?.carriedTreeLog;shared.key=selected.key;shared.entity=entity;shared.ammo=entity?.missileAmmoQuantity;shared.arrowScale=arrowScale;
   }
   asset.workshopPoseKey=selected.slot+'|'+selected.key+'|treeLog:'+!!entity?.carriedTreeLog+'|arrows:'+(entity?.missileAmmoQuantity??'default')+'|arrowScale:'+arrowScale+'|aim:'+aimKey+'|settle:'+settle;return selected.animating||settling||aimKey!==0;
  }};
  for(const facing of HEX_FACINGS){const file=pose+'-'+facing.id+'.png';const image=await createFrameImage({src,width:frame.width,height:frame.height});setDirectUnit(image,asset,facing.yawRadians);images[file]=image;sourceUrls[file]=src;poses[pose].frames[facing.id]=file;}
 }
 return {manifest:{schema:'adventure-party.sprite-set',version:1,...workshopAttackTiming(draft,weaponSlot),bowDrawDelayMs:bowAssignment?.bowTiming?(bowAssignment.bowTiming.draw-bowAssignment.start)/bowAssignment.speed*1000:0,id:'workshop-'+pack.id+'-'+appearanceCacheKey(recipe),label:draft.name,frame,facings:HEX_FACINGS.map(f=>f.id),poses,partialPoses:true,actionProfileId:weaponSlot,layout:{id:'single',resolutionPercent:200},modelScalePercent:local.renderSettings.modelScalePercent,hexScalePercent:100,render:{renderer:'direct-workshop-v1'}},images,runtimeImages:{},sourceUrls};
}



