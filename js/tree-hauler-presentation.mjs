import {bindNativeTreeHaulerActions} from './tree-hauler-native-motions.mjs';
import {createBoulderPickupSoil} from './boulder-pickup-soil.mjs';
import {savedFit} from './mob-workshop-fit-store.mjs?v=R238C306';
import {TREE_CLUB_ASSET,INDIVIDUAL_TREE_CLUBS,treeClubById,harvestedTreeClubScale,treeClubUsesOffHand} from './tree-trunk-club.mjs';
import {inferHandGripLocal,solveTwoHandedGrip,HELD_WEAPON_AXIS} from './studio-equipment.mjs?v=hand-range20';
import * as T from '../assets/vendor/three/three.module.min.js';
import {weaponGripQuaternion} from './weapon-shaft-roll.mjs?v=R238C194';
import {loadCombatModel} from './combat-model-source.mjs';
import {prepareStudioAnimations} from './studio-animations.mjs';
import {retargetHumanoidClip} from './mixamo-retarget.mjs';
import {semanticBoneMap} from './humanoid-rig.mjs';
import {removeWorkshopRootTravel} from './workshop-grounding.mjs';
export async function prepareTreeHauler(model,group,mixer,actions,prepareMaterials,draft,physicalScale){
 const nativeDurations=bindNativeTreeHaulerActions(draft,actions),durations=nativeDurations||{};
 if(!nativeDurations){
 const source=await loadCombatModel(new URL('../assets/animations/ual1/ual1-death02-source.glb',import.meta.url).href),clips=prepareStudioAnimations(source.animations);
 for(const name of ['Push_Enter','Push_Exit','PickUp_Kneeling']){
  const original=clips.find(c=>c.name===name);if(!original)throw Error('UAL source is missing '+name);
  const clip=removeWorkshopRootTravel(retargetHumanoidClip(T,original,source.scene,model,name,{mode:'world-bind-delta',hipTranslation:'scaled-world-y'}),model);
  actions.set(name,mixer.clipAction(clip));durations[name]=clip.duration;
 }
 const throwSource=await loadCombatModel(new URL('../assets/animations/throwing/goalie-throw.fbx',import.meta.url));
 const throwClip=removeWorkshopRootTravel(retargetHumanoidClip(T,throwSource.animations[0],throwSource.scene,model,'Boulder_Throw',{mode:'world-bind-delta',hipTranslation:'scaled-world-y'}),model);actions.set('Boulder_Throw',mixer.clipAction(throwClip));durations.Boulder_Throw=throwClip.duration;
 }
 const rockManifest=await fetch(new URL('../assets/models/terrain/boulders/manifest.json',import.meta.url)).then(r=>r.json());
 const rockSources=await Promise.all(rockManifest.map(m=>loadCombatModel(new URL('../'+m.file,import.meta.url)).then(g=>g.scene)));
 globalThis.adventurePartyTreeHaulerDurations=durations;
 const bones=semanticBoneMap(model),hand=bones.get('rightHand');if(!hand)throw Error('Orc right hand is unavailable');
 if(!Number.isFinite(physicalScale)||physicalScale<=0)throw Error('Tree club physical scale is unavailable');
 const clubSources=new Map(await Promise.all([{id:'tree-trunk-club',appearance:{asset:TREE_CLUB_ASSET}},...INDIVIDUAL_TREE_CLUBS].map(async c=>[c.id,(await loadCombatModel(new URL('../'+c.appearance.asset,import.meta.url))).scene])));
 const soil=createBoulderPickupSoil(group);const carried=new WeakMap();let projection=null,held=null,mesh=null,attachment=null,saved=[];
 return {capture(entity,renderProjection){if(renderProjection)projection=renderProjection;if(!entity?.carriedBoulder||!mesh){if(renderProjection)soil.update(entity,null,physicalScale,performance.now());return;}const cargo=entity.carriedBoulder;
 if(!mesh.userData.boulderGrip)mesh.userData.boulderGrip={position:mesh.position.clone(),quaternion:mesh.quaternion.clone()};
 mesh.position.copy(mesh.userData.boulderGrip.position);mesh.quaternion.copy(mesh.userData.boulderGrip.quaternion);mesh.updateWorldMatrix(true,false);
 const blend=T.MathUtils.smoothstep(cargo.gripBlend??1,0,1),origin=cargo.pickupOrigin;
 if(origin&&blend<1){
  const view=new T.Quaternion().setFromAxisAngle(new T.Vector3(0,1,0),globalThis.adventurePartyUnitViewYawOffset?.()||0);
  const height=origin.pose?.height??(rockManifest[cargo.variant].dimensionsMetres[1]*.675-(origin.buried?.15:0));
  const start=new T.Vector3(origin.x,height,origin.z).applyQuaternion(view).multiplyScalar(physicalScale).add(group.position);
  // Match the ground renderer's actual screen position through this actor's
  // calibrated camera/frame, rather than assuming metres share the same origin.
  const screen=origin.cell&&globalThis.adventurePartyBoulderPickupScreen?.(origin,height);
  if(screen&&projection){const {camera,x,y,width,height:frameHeight,anchor}=projection;camera.updateMatrixWorld(true);camera.updateProjectionMatrix();const depth=start.clone().project(camera).z;start.set((screen.x-(x-width*anchor.x))/width*2-1,1-(screen.y-(y-frameHeight*anchor.y))/frameHeight*2,depth).unproject(camera);}
  cargo.pickupSoilFloor=group.worldToLocal(start.clone()).y-height*physicalScale;
  const startQ=new T.Quaternion(...(origin.pose?.quaternion||[0,0,0,1])).premultiply(view);
  const destination=mesh.getWorldPosition(new T.Vector3()),destinationQ=mesh.getWorldQuaternion(new T.Quaternion());
  const position=start.lerp(destination,blend),rotation=startQ.slerp(destinationQ,blend);
  mesh.position.copy(mesh.parent.worldToLocal(position));mesh.quaternion.copy(mesh.parent.getWorldQuaternion(new T.Quaternion()).invert().multiply(rotation));mesh.updateWorldMatrix(false,true);
 }
 cargo.pickupBlendApplied=blend;if(renderProjection)soil.update(entity,mesh,physicalScale,performance.now());
 const p=mesh.getWorldPosition(new T.Vector3()).sub(group.position).divideScalar(physicalScale),q=mesh.getWorldQuaternion(new T.Quaternion());const undo=new T.Quaternion().setFromAxisAngle(new T.Vector3(0,1,0),-(globalThis.adventurePartyUnitViewYawOffset?.()||0));p.applyQuaternion(undo);q.premultiply(undo);const rock=entity.carriedBoulder,now=performance.now();
 // Only the body pass knows the actual sprite-camera placement. Shadow sampling
 // must not overwrite the last visible hand position with unprojected coordinates.
 if(renderProjection){
  const {camera,x,y,width,height,anchor}=renderProjection;camera.updateMatrixWorld(true);camera.updateProjectionMatrix();
  const ndc=mesh.getWorldPosition(new T.Vector3()).project(camera);
  const screen={x:x-width*anchor.x+(ndc.x+1)*width/2,y:y-height*anchor.y+(1-ndc.y)*height/2};
  const local=globalThis.adventurePartyBoulderReleasePosition?.(entity,screen,p.y);
  if(local)p.set(local.x,local.y,local.z);
  if(!rock.releasePose||now-rock.releasePose.time>8){rock.previousReleasePose=rock.releasePose;rock.releasePose={p:p.toArray(),q:q.toArray(),screen,time:now};}
 }},restore(){for(const [bone,q]of saved)bone.quaternion.copy(q);saved=[];},constrain(entity,slot){if(!mesh||!treeClubUsesOffHand(entity,slot)){if(entity)entity.treeGripDiagnostic={active:false};return;}model.traverse(b=>{if(b.isBone)saved.push([b,b.quaternion.clone()]);});const result=solveTwoHandedGrip(T,{model,attachment,iterations:24,tolerance:.012});entity.treeGripDiagnostic={active:true,error:result.error,solved:result.solved};},select(entity,now){if(!entity)return null;entity.treeActionDurations=durations;const a=entity.alive&&entity.treeInteraction;if(!a)return null;const time=Math.min(a.seconds,Math.max(0,(now-a.started)/a.duration)*a.seconds);return {slot:'tree-action',assignment:{clipId:a.name},time,key:a.name+':'+time,animating:time<a.seconds};},update(entity){
  if(!entity)return;
  const cargo=entity.alive?(entity.carriedBoulder||entity.carriedTreeLog):null;if(held===cargo)return;held=cargo;mesh?.removeFromParent();mesh=null;attachment=null;if(!held)return;
  const cached=carried.get(held);if(cached){mesh=cached.mesh;attachment=cached.attachment;hand.add(mesh);return;}
  if(entity.carriedBoulder){const copy=cloneTreeLogObject(rockSources[held.variant]),height=rockManifest[held.variant].dimensionsMetres[1];copy.scale.setScalar(1.35*physicalScale);copy.position.y=-height*.675*physicalScale;mesh=new T.Group();mesh.add(copy);mesh.position.copy(inferHandGripLocal(T,hand,model,'right'));mesh.position.z+=height*.675*physicalScale;hand.add(mesh);hand.updateWorldMatrix(true,false);const scale=hand.getWorldScale(new T.Vector3());mesh.scale.set(1/scale.x,1/scale.y,1/scale.z);prepareMaterials(mesh);carried.set(held,{mesh,attachment:null});return;}
  const club=treeClubById(held.clubId),metresToModel=physicalScale,copy=cloneTreeLogObject(clubSources.get(club.id));
  const clubFit=savedFit(draft,'main',club.id);
  const assetScale=held.clubId?(clubFit?.sizePercent??100)/100:harvestedTreeClubScale(held.lengthMetres,clubFit?.sizePercent??75);
  copy.scale.setScalar(assetScale*metresToModel);
  mesh=new T.Group();mesh.name='Treebreaker held trunk';mesh.add(copy);
  if(clubFit?.position)mesh.position.fromArray(clubFit.position);
  else mesh.position.copy(inferHandGripLocal(T,hand,model,'right'));
  const fit=clubFit||savedFit(draft,'main','two-handed-battle-axe');
  if(fit)mesh.quaternion.copy(weaponGripQuaternion(T,fit.rotation,club.appearance.primaryAxis,fit.shaftRollDegrees||0));
  else mesh.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),new T.Vector3(...HELD_WEAPON_AXIS));
  hand.add(mesh);hand.updateWorldMatrix(true,false);const worldScale=hand.getWorldScale(new T.Vector3());mesh.scale.set(1/worldScale.x,1/worldScale.y,1/worldScale.z);
  attachment={model:copy,weapon:{inchesPerLocalUnit:1/.0254,handsRequired:2,primaryAxis:[0,1,0],secondaryGrip:held.clubId?club.appearance.secondaryGrip:[0,Math.min(.4,held.lengthMetres*.15)/assetScale,0],calibratedLengthInches:1/.0254},secondaryGripOffsetInches:clubFit?.secondaryGripOffsetInches||[0,0,0]};
  prepareMaterials(mesh);carried.set(held,{mesh,attachment});group.updateMatrixWorld(true);
 }};
}

export function cloneTreeLogObject(object){
 const copy=object.clone(true);copy.visible=true;copy.traverse(o=>{if(!o.isMesh)return;o.visible=true;o.geometry=o.geometry.clone();const array=Array.isArray(o.material),materials=[o.material].flat().map(m=>{const c=m.clone();c.visible=true;for(const[k,v]of Object.entries(c))if(v?.isTexture)c[k]=v.clone();return c;});o.material=array?materials:materials[0];});
 return copy;
}
