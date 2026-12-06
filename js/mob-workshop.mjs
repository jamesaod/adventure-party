import {spearPreviewHands} from './workshop-spear-preview.mjs';
import {editingDraftKey,chooseEditingDraft} from './workshop-editing-drafts.mjs';
import {applyTailoredAnimationLabels} from './tailored-animation-labels.mjs';
import {isTailoredAnimation} from './workshop-animation-browser.mjs';
import {workshopSpearWielding} from './spear-wielding.mjs';
import {WEAPON_ACTIONS,isIdleSlot} from './workshop-action-slots.mjs';
import {migrateSavedFlailBakes} from './flail-bake-signature.mjs';
import {contextualAssignment} from './workshop-animation-context.mjs';
import {levelBowDraw} from './level-bow-draw.mjs';
import {referenceWeaponFit} from './reference-weapon-fit.mjs';
import {createFlailPanel} from './workshop-flail.mjs?v=saved-bakes1';
let flailPanel=null;
import {addSunnyCombatLighting,prepareSunnyCombatMaterials} from './workshop-sunny-lighting.mjs?v=uniform-sun-preview2';
import {retargetKevinClip} from './kevin-animation-retarget.mjs';
import {createKevinLibrary} from './workshop-kevin-library.mjs';
import {createAnimationBrowser} from './workshop-animation-browser.mjs?v=animation-filters1';
import {createModelGallery} from './workshop-model-gallery.mjs?v=uniform-sun-preview2';
import {EQUIPMENT_POSITION_LIMITS} from './equipment-position-limits.mjs';
import {listPublishedWorkshopMobs,openPublishedWorkshopMob} from './workshop-published-mobs.mjs?v=R238C471';
import {BACK_ITEMS,createStudioBackEquipment} from './studio-back-equipment.mjs?v=R238C312';
import {createQuiverArrowEditor} from './workshop-quiver-arrows.mjs?v=R238C312';
import {normalizeQuiverArrows} from './quiver-arrow-settings.mjs?v=R238C312';
import {createWorkshopArrowPreview} from './workshop-arrow-preview.mjs?v=R238C312';
import {buildBowSequence,bowSequenceTiming,bowSequenceSourceTiming} from './bow-animation-sequence.mjs?v=R238C310';
import {createAnimationTimeline,timelineHandles,sourceToPlayback} from './animation-timeline.mjs?v=R238C310';
import {createWorkshopGrounding,removeWorkshopRootTravel,isWorkshopLocomotionClip} from './workshop-grounding.mjs?v=walk-ground1';
import {applyModelUpAxis} from './workshop-model-axis.mjs';
import {bowPickupTime,validateBowTiming,warmBowMaterials} from './equipment-visual-states.mjs';
import {validateWorkshopProject} from './mob-workshop-project.mjs?v=R238C471';
import {workshopRuntimeSupport} from './workshop-runtime-support.mjs?v=prepared-spells1';
import {savedFit,saveFit,resetFit,migrateFits} from './mob-workshop-fit-store.mjs?v=R238C306';
import {captureHandCalibration,applyHandCalibration} from './mob-workshop-fit-core.mjs?v=hand-range20';
import {createHitPointPanel} from './workshop-hit-points-panel.mjs?v=R238C471';
import {createWorkshopRacePanel} from './workshop-race-panel.mjs?v=R238C311';
import {createCreaturePanel} from './mob-workshop-creature-panel.mjs?v=workshop-tabs1';
import {creatureDefinition,creatureIssues} from './mob-workshop-creature.mjs?v=scored-ai1';
import {orcWeaponFit} from './orc-weapon-fit.mjs';
import {createHandPose,normalizeHandPose,GRIP_PRESETS} from './mob-workshop-hand-pose.mjs';
import * as THREE from 'three';
import {createWorkshopFit} from './mob-workshop-fit.mjs?v=hand-range20';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {FBXLoader} from 'three/addons/loaders/FBXLoader.js';
import {zipSync,unzipSync,strToU8,strFromU8} from '../assets/vendor/three/addons/libs/fflate.module.js';
import {prepareStudioAnimations,sliceAnimationClip} from './studio-animations.mjs';
import {retargetHumanoidClip} from './mixamo-retarget.mjs';
import {restoreAnimationSkinBindPose} from './repository-fbx-animations.mjs';
import {STUDIO_WEAPONS,STUDIO_OFF_HAND_WEAPONS,createStudioEquipment,weaponAssetUrl} from './studio-equipment.mjs?v=hand-range20';
import {STUDIO_SHIELDS,createStudioShield} from './studio-shield.mjs';
import {ITEM_CATALOG} from './item-catalog.mjs';
import {ACTION_SLOTS,MODULES,WORKSHOP_CLASSES,newDraft,assignClip,readiness,validateDraft,resolveAssignment} from './mob-workshop-core.mjs?v=weapon-loadouts1';

const $=id=>document.getElementById(id),root=new URL('../',import.meta.url);
const fitBaselines={};
let previewAssignment=null,lastBundleSocket=null,previewActionSlot=null;
let timeline=null;
let racePanel=null,hpPanel=null;
let publishedMobs=[],modelGallery=null;
let restoreLoadedPose=()=>{};
let previewGrounding=null,previewGrounded=false;
function resetPreviewGrounding(){if(previewGrounded)previewGrounding?.reset();previewGrounded=false;}
function groundWalkPreview(){if(current&&isWorkshopLocomotionClip(draft,draft.clips.find(c=>c.id===selected))){previewGrounding?.apply();previewGrounded=true;}}
import {createWeaponLoadoutPanel} from './workshop-weapon-loadout-panel.mjs?v=columns2';
import {setModelAppearance,normalizeModelAppearance} from './workshop-model-appearance.mjs';
let draft=newDraft(),files={},model=null,mixer=null,current=null,selected='',playing=false,busy=false,models=[],baseHeight=1;
const status=(text,error=false)=>{$('status').textContent=text;$('status').classList.toggle('error',error);};
function run(fn){return async e=>{if(busy){status('Please wait for the current operation to finish.');return;}busy=true;const locked=[...document.querySelectorAll('input,select,button')].map(el=>[el,el.disabled]);for(const [el] of locked)el.disabled=true;try{await fn(e);await prepareArrowPreview();}catch(e){console.error(e);status(e.message,true);}finally{for(const [el,disabled] of locked)el.disabled=disabled;busy=false;document.getElementById("undoBowReferenceSetup").disabled=!bowReferenceUndo||bowReferenceUndo.model!==model||draft.equipment.main!==bowReferenceUndo.id;animationBrowser.syncDisabled();kevinLibrary.render();handAvailability();fillGrips(false);syncPublishedMobControls();syncArrowPickupControls();refreshTimeline();update();}};}
function dispose(object){object?.traverse(o=>{o.geometry?.dispose();for(const m of [].concat(o.material||[])){for(const v of Object.values(m))if(v?.isTexture)v.dispose();m.dispose();}});}
const scene=new THREE.Scene();scene.background=new THREE.Color('#27313b');
const camera=new THREE.PerspectiveCamera(38,1,.01,1000);camera.position.set(3,2.2,4);
const renderer=new THREE.WebGLRenderer({antialias:true});renderer.setPixelRatio(Math.min(devicePixelRatio,2));renderer.outputColorSpace=THREE.SRGBColorSpace;renderer.toneMapping=THREE.ACESFilmicToneMapping;renderer.toneMappingExposure=1.15;
$('viewport').append(renderer.domElement);
const controls=new OrbitControls(camera,renderer.domElement);controls.target.set(0,1,0);
// Clear-sky noon battlefield reference.
addSunnyCombatLighting(scene);
scene.add(new THREE.GridHelper(10,20,0x8396a0,0x46535c));const holder=new THREE.Group();scene.add(holder);
const managers={back:createStudioBackEquipment({THREE,loadAsset:item=>new GLTFLoader().loadAsync(new URL(item.file,root).href).then(g=>g.scene),disposeObject:dispose}),main:createStudioEquipment({THREE,loadAsset:w=>new GLTFLoader().loadAsync(weaponAssetUrl(w,root).href).then(g=>g.scene),disposeObject:dispose}),off:createStudioEquipment({THREE,offHand:true,loadAsset:w=>new GLTFLoader().loadAsync(weaponAssetUrl(w,root).href).then(g=>g.scene),disposeObject:dispose}),shield:createStudioShield({THREE,loadAsset:w=>new GLTFLoader().loadAsync(new URL(w.file,root).href).then(g=>g.scene),disposeObject:dispose})};
const fitManagers={...managers};
function saveAttachmentFit(slot,settings){saveFit(draft,slot==='quiverArrows'?'back':slot,slot==='quiverArrows'?managers.back.snapshot().settings:settings);}
const fitTool=createWorkshopFit({THREE,scene,camera,renderer,controls,managers:fitManagers,$,
 getSlot:()=>$('gripSlot').value,isActive:()=>MODULES[draft.step][0]==='equipment',
 pause:()=>{playing=false;},changed:settings=>{saveAttachmentFit($('gripSlot').value,settings);draft.checks.equipment=false;$('equipment').checked=false;fillGrips(false);update();prepareArrowPreview().catch(e=>status(e.message,true));},status});
new ResizeObserver(()=>{const v=$('viewport');if(!v.clientWidth||!v.clientHeight)return;renderer.setSize(v.clientWidth,v.clientHeight);camera.aspect=v.clientWidth/v.clientHeight;camera.updateProjectionMatrix();}).observe($('viewport'));
const handPose=createHandPose(THREE);
const contactMarker=new THREE.Mesh(new THREE.SphereGeometry(.008,12,8),new THREE.MeshBasicMaterial({color:0xffcc44,depthTest:false}));contactMarker.renderOrder=1000;
const arrowPreview=createWorkshopArrowPreview({THREE,main:managers.main,back:managers.back,
 loadQuiver:()=>new GLTFLoader().loadAsync(new URL(BACK_ITEMS.find(item=>item.id==='empty-quiver').file,root).href).then(g=>g.scene),disposeObject:dispose});
fitManagers.quiverArrows=createQuiverArrowEditor({back:managers.back,preview:arrowPreview});
function pickupAssignment(){return previewAssignment?.bowTiming?previewAssignment:draft.assignments.bow?.[0];}
async function prepareArrowPreview(){
 const assignment=pickupAssignment(),source=draft.clips.find(c=>c.id===assignment?.clipId);
 await arrowPreview.prepare({model,source,assignment,clip:()=>bound(source),handPose,handSettings:handValue(),
  backId:draft.equipment.back??'auto',arrows:managers.back.snapshot().settings.arrows,
  fitKey:[draft.height,draft.modelUpAxis,...['position','rotation','sizePercent'].map(k=>managers.back.snapshot().settings[k])]});
 syncArrowPickupControls();
 const bundle=arrowPreview.bundle(),bundleChanged=bundle!==lastBundleSocket;lastBundleSocket=bundle;
 if(bundleChanged&&$('gripSlot').value==='quiverArrows')fitTool.refresh();
}
function syncArrowPickupControls(){
 const time=bowPickupTime(pickupAssignment()),origin=arrowPreview.origin();
 $('goToArrowPickup').disabled=busy||time==null||!origin||!managers.main.getArrowPickup();
 $('arrowPickupStatus').textContent=origin?'Cyan marks the arrow’s starting nock. Use Quiver arrow bundle to move or rotate the arrows; Back adjusts the quiver housing.'
  :(draft.equipment.back??'auto')==='auto'?'Automatic pickup needs a supported bow and a Bow animation with time before Draw.'
  :'Choose a Quiver or Automatic bow quiver to see the pickup point.';
}
async function goToArrowPickup(){
 const assignment=pickupAssignment(),time=bowPickupTime(assignment);
 if(time==null)throw Error('Assign a Bow animation with time before Draw first.');
 choose(assignment.clipId,assignment);playing=false;
 current.paused=false;current.enabled=true;current.time=time-assignment.start;
 managers.main.restoreConstraints();handPose.restore();mixer.update(0);
 $('time').value=current.time;$('clock').textContent=current.time.toFixed(2)+' s';
 await prepareArrowPreview();
 status('Paused at arrow pickup. Cyan marks the starting nock; rotate the view or adjust the Back quiver to check the fit.');
}
$('goToArrowPickup').onclick=run(goToArrowPickup);
function handValue(){return normalizeHandPose(draft.equipment.primaryHandPose);}
function changeHand(p){draft.equipment.primaryHandPose=normalizeHandPose(p);draft.checks.equipment=false;$('equipment').checked=false;update();prepareArrowPreview().catch(e=>status(e.message,true));}
const handFields=[...['X','Y','Z'].map((a,i)=>['wrist',i,'Wrist '+a,90]),...['Index','Middle','Ring','Pinky','Thumb'].map((a,i)=>['curl',i,a+' curl',110]),['opposition',0,'Thumb opposition',90]];
for(const [key,i,label,limit] of handFields){const l=document.createElement('label');l.textContent=label+' (degrees)';const input=document.createElement('input');input.type='range';input.min=-limit;input.max=limit;input.step=1;input.id='hand-'+key+i;const out=document.createElement('output');input.oninput=()=>{const p=handValue();if(key==='opposition')p[key]=+input.value;else p[key][i]=+input.value;out.textContent=input.value+'°';changeHand(p);$('handPreset').value='';};l.append(input,out);$('handFields').append(l);}
function fillHand(){const p=handValue();$('handAxis').value=p.axis;for(const [key,i] of handFields){const input=$('hand-'+key+i);input.value=key==='opposition'?p[key]:p[key][i];input.nextSibling.textContent=input.value+'°';}}
$('handPreset').onchange=()=>{const p=handValue();p.curl=[...GRIP_PRESETS[$('handPreset').value]];p.axis='anatomical';p.opposition=0;if($('handPreset').value==='authored')p.wrist=[0,0,0];changeHand(p);fillHand();};
$('handAxis').onchange=()=>{changeHand({...handValue(),axis:$('handAxis').value});};
$('resetHand').onclick=()=>{changeHand({});$('handPreset').value='authored';fillHand();};
let handInfo={hand:null,fingers:[]};
function handAvailability(){const info=handInfo;for(const id of ['handPreset','handAxis','resetHand'])$(id).disabled=!info.hand;for(const [key,i] of handFields)$('hand-'+key+i).disabled=!info.hand||(key==='curl'&&!info.fingers.includes(['index','middle','ring','pinky','thumb'][i]))||(key==='opposition'&&!info.fingers.includes('thumb'));}
function bindHand(){const info=handInfo=handPose.bind(model);$('handRig').textContent=info.hand?info.hand+' · '+info.fingers.length+' complete finger chains':'No supported right-hand bone. Hand controls unavailable.';for(const [key,i] of handFields){$('hand-'+key+i).disabled=!info.hand||(key==='curl'&&!info.fingers.includes(['index','middle','ring','pinky','thumb'][i]))||(key==='opposition'&&!info.fingers.includes('thumb'));}handAvailability();fillHand();}
handAvailability();
let last=0;
renderer.setAnimationLoop(now=>{const dt=Math.min(.1,(now-last)/1000);last=now;if(document.hidden||$('center').hidden)return;resetPreviewGrounding();managers.main.restoreConstraints();handPose.restore();if(mixer&&playing){mixer.update(dt);$('time').value=current?.time||0;$('clock').textContent=(current?.time||0).toFixed(2)+' s';}groundWalkPreview();handPose.apply(handValue());managers.main.applyConstraints({handsRequired:spearPreviewHands(draft.equipment,draft.clips.find(c=>c.id===selected),previewActionSlot)});const socket=managers.main.getAttachmentSocket();if(socket&&contactMarker.parent!==socket)socket.add(contactMarker);contactMarker.visible=!!socket&&MODULES[draft.step][0]==='equipment'&&$('palmMarker').checked;if(socket){const scale=socket.getWorldScale(new THREE.Vector3());contactMarker.scale.set(1/scale.x,1/scale.y,1/scale.z);}const bowTime=(previewAssignment?.start||0)+(current?.time||0),arrowState=arrowPreview.sample(previewAssignment,bowTime,MODULES[draft.step][0]==='equipment'&&$('arrowPickupMarker').checked),drawn=arrowState.phase==='nocked';const bowState=!previewAssignment?.bowTiming?'String at rest':drawn?'String follows drawing hand':bowTime>=previewAssignment.bowTiming.release?'Released — string at rest':arrowState.phase==='carry'?'Arrow follows drawing hand':'Arrow in quiver — string at rest';if($('bowState').textContent!==bowState)$('bowState').textContent=bowState;syncTimelineCursor();controls.update();if(model)warmBowMaterials(renderer,scene,camera,model);prepareSunnyCombatMaterials(model);flailPanel?.sample(current?.time||0);renderer.render(scene,camera);});
function fit(){const h=draft.height;controls.target.set(0,h*.5,0);camera.position.set(h*1.45,h*.95,h*2.2);camera.near=Math.max(.005,h/1000);camera.far=Math.max(100,h*30);camera.updateProjectionMatrix();controls.update();}
function groundModel(){resetPreviewGrounding();holder.scale.setScalar(draft.height/baseHeight);holder.position.set(0,0,0);holder.updateMatrixWorld(true);const b=new THREE.Box3().setFromObject(model,true);holder.position.y=-b.min.y;holder.updateMatrixWorld(true);previewGrounding=createWorkshopGrounding(THREE,model,holder);}
async function parseModel(data,name,path=''){if(/\.fbx$/i.test(name)){const scene=new FBXLoader().parse(data,path);return {scene,animations:prepareStudioAnimations(scene.animations||[])};}if(!/\.glb$/i.test(name))throw Error('Choose an embedded GLB or FBX file.');return new GLTFLoader().parseAsync(data,path);}
function portable(clip){const c=clip.clone();for(const t of c.tracks){const dot=t.name.lastIndexOf('.'),key=t.name.slice(0,dot),node=model.getObjectByProperty('uuid',key)||model.getObjectByName(key);if(!node?.name)throw Error('Unsupported animation binding: '+t.name);let count=0;model.traverse(o=>{if(o.name===node.name)count++;});if(count!==1)throw Error('Animation node names must be unique: '+node.name);t.name=node.name+t.name.slice(dot);}return THREE.AnimationClip.toJSON(c);}
function bound(c){const clip=THREE.AnimationClip.parse(c.data);for(const t of clip.tracks){const dot=t.name.lastIndexOf('.'),node=model.getObjectByName(t.name.slice(0,dot));if(!node)throw Error('Animation does not match model: '+t.name);t.name=node.uuid+t.name.slice(dot);}return isWorkshopLocomotionClip(draft,c)?removeWorkshopRootTravel(clip,model,{locomotion:true}):clip;}
function addClip(clip){const c={id:crypto.randomUUID(),name:clip.name||'Animation',duration:clip.duration,data:portable(clip)};draft.clips.push(c);return c;}
async function installModel(data,meta,restore=false){
 arrowPreview.reset();previewAssignment=null;
 fitTool.detach();managers.main.restoreConstraints();handPose.restore();contactMarker.removeFromParent();
 const loaded=await parseModel(data,meta.file,new URL('.',new URL(meta.path||meta.file,root)).href);
 // Preflight before disposing the visible project. Valid clip JSON is not enough:
 // every named binding must also exist exactly once on this particular rig.
 loaded.scene.updateMatrixWorld(true);
 const incomingHeight=new THREE.Box3().setFromObject(loaded.scene,true).getSize(new THREE.Vector3()).y;
 try{
  if(!Number.isFinite(incomingHeight)||incomingHeight<=0)throw Error('The model has no visible geometry.');
  if(restore)for(const clip of draft.clips)for(const track of clip.data.tracks){
   const name=track.name.slice(0,track.name.lastIndexOf('.'));let count=0;
   loaded.scene.traverse(node=>{if(node.name===name)count++;});
   if(count!==1)throw Error('Animation binding is missing or ambiguous on this model: '+track.name);
  }
 }catch(error){dispose(loaded.scene);throw error;}
 for(const manager of Object.values(managers))await manager.setModel(null,{});
 mixer?.stopAllAction();if(model){mixer?.uncacheRoot(model);holder.remove(model);dispose(model);}model=loaded.scene;model.userData.workshopPhysicalEquipment=true;holder.scale.setScalar(1);holder.position.set(0,0,0);holder.add(model);setModelAppearance(model,draft.modelAppearance,{preview:true});model.updateMatrixWorld(true);
 const loadedTransforms=[];model.traverse(node=>loadedTransforms.push([node,node.position.clone(),node.quaternion.clone(),node.scale.clone()]));
 restoreLoadedPose=()=>{for(const [node,position,quaternion,scale] of loadedTransforms){node.position.copy(position);node.quaternion.copy(quaternion);node.scale.copy(scale);}model.updateMatrixWorld(true);};
 baseHeight=incomingHeight;applyModelUpAxis(THREE,holder,restore?(draft.modelUpAxis||'Y'):'Y');holder.updateMatrixWorld(true);baseHeight=new THREE.Box3().setFromObject(model,true).getSize(new THREE.Vector3()).y;
 mixer=new THREE.AnimationMixer(model);current=null;playing=false;selected='';
 if(!restore){draft.modelUpAxis='Y';draft.model=meta;draft.clips=[];draft.assignments={};draft.checks.ground=false;draft.checks.equipment=false;draft.equipment.grips={};draft.equipment.fitsByItem={};draft.equipment.fitStoreVersion=1;delete draft.equipment.handCalibrations;delete draft.equipment.primaryHandPose;files={'model.bin':data};for(const clip of prepareStudioAnimations(loaded.animations||[]))addClip(clip);}
 bindHand();groundModel();fit();$('empty').hidden=true;await loadEquipment();renderClips();renderSlots();update();status(`Loaded ${meta.label}. ${draft.clips.length} embedded animations. Import or load shared animations to add more.`);
}
async function ensureFlailAttack(){
 const slots=['one-handed-swing','one-handed-shield'];
 if(draft.equipment.main!=='flail'){const saved=draft.flailAttackDefaults;if(saved?.active){for(const s of slots)if(draft.assignments[s]?.[0]?.clipId===saved.clipId)draft.assignments[s]=saved.previous[s]||[];saved.active=false;renderSlots();}return;}
 if(draft.flailAttackDefaults?.active)return;
 let c=draft.clips.find(c=>c.sourceAnimation==='Attack1H04_R'&&c.sourceVariant==='M');
 if(!c){status('Preparing flail default: Kevin Attack1H04_R…');managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();mixer.uncacheRoot(model);playing=false;current=null;previewAssignment=null;resetPreviewGrounding();restoreLoadedPose();model.updateWorldMatrix(true,true);
 const source=await new GLTFLoader().loadAsync(new URL('.local/kevin-animations/melee-M-00.glb',root).href);
 try{const original=source.animations.find(c=>c.name==='Attack1H04_R');if(!original)throw Error('Kevin Attack1H04_R unavailable');const clip=retargetKevinClip(THREE,original,source.scene,model,{label:'Kevin melee M · Attack1H04_R'});c={id:crypto.randomUUID(),name:clip.name,duration:clip.duration,data:portable(clip),category:'attack',sourceLibrary:'kevin',sourceKey:'flail-default:Attack1H04_R',sourcePack:'melee',sourceVariant:'M',sourceAnimation:'Attack1H04_R'};draft.clips.push(c);}finally{dispose(source.scene);}}
 draft.flailAttackDefaults={active:true,clipId:c.id,previous:Object.fromEntries(slots.map(s=>[s,structuredClone(draft.assignments[s]||[])]))};
 for(const s of slots)assignClip(draft,s,{clipId:c.id,start:0,end:c.duration,speed:1,loop:false});renderClips();renderSlots();choose(c.id,draft.assignments['one-handed-swing'][0]);
}
async function loadEquipment(){flailPanel?.clear();arrowPreview.reset();contactMarker.removeFromParent();fitTool.detach();if(!model)return;for(const [slot,manager] of Object.entries(managers)){const id=draft.equipment[slot]??(slot==='back'?'auto':'none');const baseline=slot==='back'?{item:id}:referenceWeaponFit(THREE,model,STUDIO_WEAPONS.find(w=>w.id===id),slot)||orcWeaponFit(draft.model?.id,STUDIO_WEAPONS.find(w=>w.id===id),slot)||{[slot==='shield'?'leftHandShield':'rightHand']:id};await manager.setModel(model,baseline);fitBaselines[slot]=structuredClone(manager.snapshot().settings);const settings=savedFit(draft,slot)||applyHandCalibration(THREE,fitBaselines[slot],['shield','back'].includes(slot)?null:draft.equipment.handCalibrations?.[slot]);await manager.select(settings);const snap=manager.snapshot();if(snap.error)throw Error(snap.error);saveFit(draft,slot,snap.settings);}fillGrips();await ensureFlailAttack();}

function choose(id,a=null,actionSlot=null){applyTailoredAnimationLabels(draft.clips);flailPanel?.clear();resetPreviewGrounding();const c=draft.clips.find(c=>c.id===id);if(!c||!model)return;previewActionSlot=actionSlot;if(!a&&c.bowSequence)a={clipId:c.id,start:0,end:c.duration,speed:1,loop:false,bowTiming:bowSequenceTiming(c.bowSequence)};if(!a)a=contextualAssignment(draft,id);selected=id;$('start').value=a?.start??0;$('end').value=a?.end??c.duration;$('speed').value=a?.speed??1;$('loop').checked=a?.loop??true;$('bowMarkers').checked=!!a?.bowTiming;$('bowDraw').value=a?.bowTiming?.draw??a?.start??0;$('bowRelease').value=a?.bowTiming?.release??a?.end??c.duration;if(a?.mode==='pose'){previewAssignment=a;managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();mixer.uncacheRoot(model);current=mixer.clipAction(bound(c));current.play();current.time=a.start;mixer.update(0);current.paused=true;playing=false;$('time').max=c.duration;$('time').value=a.start;$('clock').textContent=a.start.toFixed(2)+' s';$('preview').textContent=c.name+' — frozen pose';}else{previewAssignment=a;playRange();}renderClips();refreshTimeline();flailPanel?.preview().catch(e=>status(e.message,true));}
function range(){const c=draft.clips.find(c=>c.id===selected);if(!c)throw Error('Select an animation first.');const a={clipId:c.id,start:Number($('start').value),end:Number($('end').value),speed:Number($('speed').value),loop:$('loop').checked};if($('bowMarkers').checked)a.bowTiming={...(previewAssignment?.clipId===a.clipId&&previewAssignment.bowTiming?.pickup!=null?{pickup:previewAssignment.bowTiming.pickup}:{}),draw:Number($('bowDraw').value),release:Number($('bowRelease').value)};if(a.bowTiming?.pickup!=null){if(a.bowTiming.draw<=a.start)delete a.bowTiming.pickup;else a.bowTiming.pickup=Math.max(a.start,Math.min(a.bowTiming.pickup,a.bowTiming.draw-.001));}validateBowTiming(a);return a;}
function playRange(){resetPreviewGrounding();if(!model)throw Error('Load a model first.');const a=range(),c=draft.clips.find(c=>c.id===a.clipId);if(a.speed<.1||a.speed>4)throw Error('Speed must be 0.1–4.');previewAssignment=a;const clip=sliceAnimationClip(bound(c),a.start,a.end,c.name);managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();mixer.uncacheRoot(model);current=mixer.clipAction(clip);current.setLoop(a.loop?THREE.LoopRepeat:THREE.LoopOnce,a.loop?Infinity:1);current.clampWhenFinished=true;current.timeScale=a.speed;current.play();mixer.update(0);playing=true;$('preview').textContent=c.name;$('time').max=clip.duration;$('time').value=0;flailPanel?.preview().catch(e=>status(e.message,true));}

// Marker editing changes the current preview without restarting its pose or clock.
function refreshBowTiming(){
 if(!previewAssignment)throw Error('Preview an animation range first.');
 const next={...previewAssignment};
 if($('bowMarkers').checked)next.bowTiming={...next.bowTiming,draw:Number($('bowDraw').value),release:Number($('bowRelease').value)};
 else delete next.bowTiming;
 if(next.bowTiming?.pickup!=null){if(next.bowTiming.draw<=next.start)delete next.bowTiming.pickup;else next.bowTiming.pickup=Math.max(next.start,Math.min(next.bowTiming.pickup,next.bowTiming.draw-.001));}
 validateBowTiming(next);const previous=previewAssignment;previewAssignment=next;try{syncSequenceEvents();}catch(error){previewAssignment=previous;throw error;}refreshTimeline();
}
for(const id of ['bowMarkers','bowDraw','bowRelease'])$(id).onchange=run(refreshBowTiming);
function markBowTime(id){
 if(!current||!previewAssignment)throw Error('Preview an animation range first.');
 playing=false;$('bowMarkers').checked=true;
 $(id).value=((previewAssignment.start||0)+current.time).toFixed(3);
 refreshBowTiming();status('Preview marker updated. Apply to Bow assignment to save it.');
}
$('bowDrawHere').onclick=run(()=>markBowTime('bowDraw'));
$('bowReleaseHere').onclick=run(()=>markBowTime('bowRelease'));
$('saveBowTiming').onclick=run(()=>{
 if(!$('bowMarkers').checked)throw Error('Enable Bow string timing first.');
 if(draft.clips.find(c=>c.id===selected)?.bowSequence){composeSequence(true,{paused:true,seek:(previewAssignment?.start||0)+(current?.time||0)});return;}assignClip(draft,'bow',range());renderSlots();update();
 status('Bow animation and string timing assigned. Save draft or export to keep your changes.');
});


// Source trims remain visible on the fixed timeline; combat receives one baked clip.
const bowEditor=document.createElement('details');bowEditor.open=false;
bowEditor.innerHTML='<summary>Bow attack sequence — Notch → Shoot</summary><p>Choose the clips below, then use the timeline to trim and place events. String attaches is the instant the string connects to the arrow’s nock.</p>';
for(const part of ['notch','shoot']){const row=document.createElement('div');row.className='row';row.innerHTML='<label>'+part+' clip<select id="seq-'+part+'"></select></label>'+['start','end','speed'].map(k=>'<label>'+k+'<input type="number" step=".01" id="seq-'+part+'-'+k+'" value="'+(k==='start'?0:1)+'"></label>').join('');bowEditor.append(row);}
bowEditor.insertAdjacentHTML('beforeend','<div class="row"><label>Blend (s)<input id="seq-blend" type="number" step=".01" value=".08"></label><label>String attaches (Notch s)<input id="seq-draw" type="number" step=".01" value=".625"></label><label>Arrow release (Shoot s)<input id="seq-release" type="number" step=".01" value=".1"></label><button id="seq-preview">Preview full sequence</button><button id="seq-apply">Apply sequence to Bow</button></div>');
$('saveBowTiming').closest('.playback').append(bowEditor);
flailPanel=createFlailPanel({THREE,host:$('saveBowTiming').closest('.playback'),getContext:()=>({draft,model,fit:managers.main.snapshot().settings,socket:managers.main.getAttachmentSocket(),scene,selected,bound,previewAssignment}),resolve:resolveAssignment,choose,run,status,loadAsset:file=>new GLTFLoader().loadAsync(new URL(file,root).href).then(g=>g.scene)});
let sequenceDraft=null,sequenceOwner=null;
function readSequenceRecipe(){
 const recipe={blend:+$('seq-blend').value,draw:+$('seq-draw').value,release:+$('seq-release').value};
 for(const part of ['notch','shoot'])recipe[part]={clipId:$('seq-'+part).value,...Object.fromEntries(['start','end','speed'].map(k=>[k,+$('seq-'+part+'-'+k).value]))};
 return recipe;
}
function writeSequenceRecipe(recipe){
 for(const part of ['notch','shoot']){$('seq-'+part).value=recipe[part].clipId;for(const k of ['start','end','speed'])$('seq-'+part+'-'+k).value=recipe[part][k];}
 for(const k of ['blend','draw','release'])$('seq-'+k).value=recipe[k];
}
function fillBowSequence(){
 const selectedClip=draft.clips.find(c=>c.id===selected),saved=selectedClip?.bowSequence?selectedClip:draft.clips.find(c=>c.id===draft.assignments.bow?.[0]?.clipId);
 const restore=sequenceDraft!==draft||(selectedClip?.bowSequence&&sequenceOwner!==selectedClip.id);
 for(const part of ['notch','shoot']){
  const el=$('seq-'+part),old=el.value;
  el.replaceChildren(new Option('Choose clip…',''),...draft.clips.filter(c=>!c.bowSequence).map(c=>new Option(c.name,c.id)));
  el.value=draft.clips.some(c=>c.id===old&&!c.bowSequence)?old:(draft.clips.find(c=>c.name==='UAL2 Bow '+(part==='notch'?'Notch':'Shoot'))?.id||'');
  if(el.value!==old)resetSequencePart(part);
 }
 if(restore&&saved?.bowSequence)writeSequenceRecipe(saved.bowSequence);
 sequenceDraft=draft;if(selectedClip?.bowSequence)sequenceOwner=selectedClip.id;
}
function resetSequencePart(part){
 const c=draft.clips.find(c=>c.id===$('seq-'+part).value);
 $('seq-'+part+'-start').value=0;$('seq-'+part+'-end').value=c?.duration||1;$('seq-'+part+'-speed').value=1;
 $('seq-'+(part==='notch'?'draw':'release')).value=part==='notch'?(c?.duration||1)*.25:Math.min(.1,(c?.duration||1)*.1);
}
function composeSequence(apply,{paused=false,seek=0}={}){
 if(!model)throw Error('Load a model first.');
 const recipe=readSequenceRecipe(),sources=['notch','shoot'].map(p=>draft.clips.find(c=>c.id===recipe[p].clipId));
 if(sources.some(c=>!c))throw Error('Select both bow clips.');
 const result=buildBowSequence(...sources.map(bound),recipe);
 // Never overwrite a clip referenced by an assignment while editing a preview.
 const assigned=new Set(Object.values(draft.assignments).flat().map(a=>a.clipId));
 let c=draft.clips.find(c=>c.bowSequencePreview&&!assigned.has(c.id));
 if(c){c.data=portable(result.clip);c.duration=result.clip.duration;}else c=addClip(result.clip);
 c.bowSequence=structuredClone(recipe);c.bowSequencePreview=!apply;
 const a={clipId:c.id,start:0,end:c.duration,speed:1,loop:false,bowTiming:result.bowTiming};
 if(apply){assignClip(draft,'bow',a);renderSlots();}
 choose(c.id,a);if(paused)seekPreviewTime(seek);
 status(apply?'Bow sequence and event timing assigned for combat. Save draft or export to keep them.':'Preview updated. Apply sequence to Bow to use these trims and markers in combat.');
}
for(const part of ['notch','shoot']){
 $('seq-'+part).onchange=()=>{resetSequencePart(part);if($('seq-notch').value&&$('seq-shoot').value)run(()=>composeSequence(false,{paused:true}))();};
 for(const key of ['start','end','speed'])$('seq-'+part+'-'+key).onchange=run(()=>composeSequence(false,{paused:true}));
}
for(const key of ['blend','draw','release'])$('seq-'+key).onchange=run(()=>composeSequence(false,{paused:true}));
$('seq-preview').onclick=run(()=>composeSequence(false));$('seq-apply').onclick=run(()=>composeSequence(true));

function sequenceTimelineModel(recipe){
 return {segments:['notch','shoot'].map((id,i)=>{const p=recipe[id],c=draft.clips.find(c=>c.id===p.clipId);return {id,label:c?.name||id,duration:c?.duration||p.end,start:p.start,end:p.end,speed:p.speed,blendOut:i===0?recipe.blend:0};}),
  events:[{id:'draw',label:'String attaches',segmentId:'notch',value:recipe.draw,beforeBlend:true},{id:'release',label:'Arrow release',segmentId:'shoot',value:recipe.release}]};
}
function refreshTimeline(){
 if(!timeline)return;
 const c=draft.clips.find(c=>c.id===selected);
 if(!c){timeline.setModel({segments:[],events:[]});return;}
 if(c.bowSequence)timeline.setModel(sequenceTimelineModel(readSequenceRecipe()));
 else{
  const a=previewAssignment,events=a?.bowTiming?[{id:'draw',label:'String attaches',segmentId:'clip',value:a.bowTiming.draw,before:'release'},{id:'release',label:'Arrow release',segmentId:'clip',value:a.bowTiming.release,after:'draw'}]:[];
  timeline.setModel({segments:[{id:'clip',label:c.name,duration:c.duration,start:a?.start??0,end:a?.end??c.duration,speed:a?.speed??1}],events,frozen:!a});
 }
 syncTimelineCursor();
}
function syncTimelineCursor(){
 if(!timeline)return;
 const c=draft.clips.find(c=>c.id===selected);
 const sourceTime=(previewAssignment?.start||0)+(current?.time||0);
 timeline.setPlayhead(c?.bowSequence?sourceTime:current?.time/(previewAssignment?.speed||1)||0);
}
function seekPreviewTime(time){
 if(!current||!mixer)return;
 managers.main.restoreConstraints();handPose.restore();playing=false;current.paused=false;current.enabled=true;
 current.time=Math.max(0,Math.min(current.getClip().duration,time-(previewAssignment?.start||0)));mixer.update(0);
 $('time').value=current.time;$('clock').textContent=current.time.toFixed(2)+' s';syncTimelineCursor();
}
function syncSequenceEvents(){
 const c=draft.clips.find(c=>c.id===selected);
 if(!c?.bowSequence||!previewAssignment?.bowTiming)return;
 const recipe=readSequenceRecipe(),events=bowSequenceSourceTiming(recipe,previewAssignment.bowTiming),next={...recipe,...events};
 const layout=sequenceTimelineModel(next),handles=timelineHandles(layout);
 for(const h of handles.filter(h=>h.kind==='event'))if(h.value<h.min-1e-6||h.value>h.max+1e-6)throw Error(h.label+' must stay within its retained source clip.');
 writeSequenceRecipe(next);
}
function onTimelineChange(next,{id,commit}){
 if(busy)return;
 const c=draft.clips.find(c=>c.id===selected),handle=timelineHandles(next).find(h=>h.id===id);
 if(!c||!handle)return;
 timeline.setModel(next);
 const seek=sourceToPlayback(next,handle.segmentId,handle.value);
 if(c.bowSequence){
  const recipe=readSequenceRecipe();
  for(const s of next.segments){Object.assign(recipe[s.id],{start:s.start,end:s.end,speed:s.speed});if(s.id==='notch')recipe.blend=s.blendOut;}
  for(const e of next.events)recipe[e.id]=e.value;
  writeSequenceRecipe(recipe);
  if(handle.kind==='event'){
   const timing=bowSequenceTiming(recipe);previewAssignment={...previewAssignment,bowTiming:timing};
   $('bowDraw').value=timing.draw;$('bowRelease').value=timing.release;seekPreviewTime(seek);
  }
  if(commit)run(()=>composeSequence(false,{paused:true,seek}))();
 }else{
  const s=next.segments[0];$('start').value=s.start;$('end').value=s.end;
  for(const e of next.events)$(e.id==='draw'?'bowDraw':'bowRelease').value=e.value;
  if(handle.kind==='event'){refreshBowTiming();seekPreviewTime(s.start+seek*s.speed);}
  if(commit)run(()=>{playRange();seekPreviewTime(s.start+seek*s.speed);status('Timeline updated. Assign this animation to keep its trims and event markers.');})();
 }
}
timeline=createAnimationTimeline({host:$('animationTimeline'),onPause:()=>{playing=false;},isLocked:()=>busy,
 onSeek:time=>{const c=draft.clips.find(c=>c.id===selected);seekPreviewTime(c?.bowSequence?time:(previewAssignment?.start||0)+time*(previewAssignment?.speed||1));},onChange:onTimelineChange});
refreshTimeline();

const kevinAssetRoot=new URL('.local/kevin-animations/',root);
const kevinLibrary=createKevinLibrary({host:$('kevinLibrary'),loadManifest:async()=>{const r=await fetch(new URL('manifest.json',kevinAssetRoot));if(!r.ok)throw Error('Kevin local library: '+r.status);return r.json();},getImported:()=>new Set(draft.clips.filter(c=>c.sourceLibrary==='kevin').map(c=>c.sourceKey)),status,onImport:entries=>run(async()=>{
 if(!model)throw Error('Load a humanoid MOB first.');const existing=new Map(draft.clips.filter(c=>c.sourceLibrary==='kevin').map(c=>[c.sourceKey,c]));const unique=[...new Map(entries.map(e=>[e.sourceKey,e])).values()],pending=unique.filter(e=>existing.get(e.sourceKey)?.kevinRetargetVersion!==(e.retargetVersion||(e.referenceBowTiming?3:2)));if(!pending.length){if(unique.length===1&&existing.has(unique[0].sourceKey))choose(existing.get(unique[0].sourceKey).id);status('These Kevin motions are already imported.');return;}
 managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();mixer.uncacheRoot(model);playing=false;current=null;previewAssignment=null;resetPreviewGrounding();restoreLoadedPose();model.updateWorldMatrix(true,true);
 let source=null,sourceFile='',prepared=[];try{for(const [i,e]of pending.entries()){status(`Adapting Kevin ${i+1}/${pending.length}: ${e.name}…`);if(e.file!==sourceFile){if(source)dispose(source.scene);source=await new GLTFLoader().loadAsync(new URL(e.file,kevinAssetRoot).href);sourceFile=e.file;}const clip=source.animations.find(c=>c.name===e.name);if(!clip)throw Error('Missing Kevin source motion: '+e.name);managers.main.restoreConstraints();handPose.restore();restoreLoadedPose();model.updateWorldMatrix(true,true);let adapted=retargetKevinClip(THREE,clip,source.scene,model,{label:e.displayName||`Kevin ${e.pack} ${e.sex} · ${e.name}`,masked:e.masked});if(e.referenceBowTiming)adapted=levelBowDraw(THREE,adapted,model,e.referenceBowTiming);prepared.push({id:existing.get(e.sourceKey)?.id||crypto.randomUUID(),kevinRetargetVersion:e.retargetVersion||(e.referenceBowTiming?3:2),referenceBowTiming:e.referenceBowTiming?structuredClone(e.referenceBowTiming):undefined,name:adapted.name,duration:adapted.duration,data:portable(adapted),category:e.category,attackType:e.attackType,tailored:isTailoredAnimation(e),tailoredLibrary:isTailoredAnimation(e),derivedFrom:e.derivedFrom?structuredClone(e.derivedFrom):undefined,sourceLibrary:'kevin',sourceKey:e.sourceKey,sourcePack:e.pack,sourceVariant:e.sex,sourceAnimation:e.name,masked:e.masked});if(i%8===0)await new Promise(resolve=>setTimeout(resolve,0));}
 for(const c of prepared){const index=draft.clips.findIndex(old=>old.id===c.id);if(index<0)draft.clips.push(c);else draft.clips[index]={...draft.clips[index],...c};}renderClips();renderSlots();if(prepared.length===1)choose(prepared[0].id);status(`Imported ${prepared.length} Kevin motion${prepared.length===1?'':'s'} onto this MOB. Save draft to keep them.`);
 }finally{if(source)dispose(source.scene);kevinLibrary.render();}
})()});


let libraryMotions=[],sharedMotions=[];
function allAnimationClips(){
 applyTailoredAnimationLabels(draft.clips);
 const imported=new Set(draft.clips.map(c=>c.sourceKey).filter(Boolean));
 return [...draft.clips.map(c=>({...c,loaded:true,sourceGroup:isTailoredAnimation(c)?'tailored':c.sourceLibrary==='kevin'?'kevin':c.sourceLibrary==='shared'?'shared':'loaded'})),
 ...libraryMotions.filter(c=>!imported.has(c.sourceKey)).map(c=>({...c,id:'kevin:'+c.sourceKey,name:c.displayName||`Kevin ${c.pack} ${c.sex} · ${c.name}`,sourceGroup:isTailoredAnimation(c)?'tailored':'kevin',libraryEntry:c})),
 ...sharedMotions.filter(c=>!draft.clips.some(d=>d.name===c.label)).map(c=>({id:'shared:'+c.file,name:c.label,sourceGroup:'shared',sharedEntry:c}))];
}
async function browseAnimation(id){
 const clip=allAnimationClips().find(c=>c.id===id);if(!clip)return;
 if(!model){status('Load a model to preview animations.',true);return;}
 if(clip.loaded&&clip.sourceLibrary==='kevin'){const entry=libraryMotions.find(e=>e.sourceKey===clip.sourceKey);if(entry&&clip.kevinRetargetVersion!==(entry.retargetVersion||(entry.referenceBowTiming?3:2))){await kevinLibrary.importEntries([entry]);return;}}
 if(clip.libraryEntry){await kevinLibrary.importEntries([clip.libraryEntry]);return;}
 if(clip.sharedEntry){await run(async()=>{const entry=clip.sharedEntry;status('Adapting '+entry.label+'…');const response=await fetch(new URL(entry.file,root));if(!response.ok)throw Error('Animation download failed: '+response.status);await importAnimations(await response.arrayBuffer(),entry.file,entry);const added=draft.clips.find(c=>c.name===entry.label)||draft.clips.at(-1);if(added){added.sourceLibrary='shared';choose(added.id);}renderSlots();})();return;}
 await run(()=>choose(id))();
}

const animationBrowser=createAnimationBrowser({category:$('animationCategory'),search:$('search'),select:$('animationSelect'),count:$('animationCount'),list:$('clips'),getClips:allAnimationClips,getSelected:()=>selected,onChoose:browseAnimation});
function renderClips(){applyTailoredAnimationLabels(draft.clips);fillBowSequence();animationBrowser.render();}
Promise.allSettled([kevinLibrary.entries().then(clips=>{libraryMotions=clips;renderClips();}),fetch(new URL('data/animation-library-sources.json',root)).then(r=>{if(!r.ok)throw Error('Shared animation catalog unavailable');return r.json();}).then(c=>{sharedMotions=[...c.animations,{label:'Sword And Shield Run',file:'assets/animations/locomotion/sword-shield-run.fbx',restoreSkinBindPose:true,retargetMode:'anatomical-aim'},{label:'Walking',file:'assets/animations/locomotion/walking-test.fbx',restoreSkinBindPose:true,retargetMode:'anatomical-aim'}];renderClips();})]).then(results=>{const failures=results.filter(r=>r.status==='rejected');if(failures.length)status('Some animation libraries could not load: '+failures.map(r=>r.reason.message).join('; '),true);});
function assign(slot,id=selected){if(id!==selected)choose(id);const a=range();if(slot==='bow'&&!a.bowTiming)a.bowTiming={draw:a.start+(a.end-a.start)*.25,release:a.start+(a.end-a.start)*.65};if(isIdleSlot(slot)&&!$('animateIdle').checked){a.start=Math.min(draft.clips.find(c=>c.id===selected).duration,($('preview').textContent.endsWith(' — frozen pose')?0:Number($('start').value))+(current?.time||0));a.end=a.start;a.mode='pose';a.loop=false;delete a.bowTiming;}if(isIdleSlot(slot)&&$('animateIdle').checked){a.mode='animation';a.loop=true;delete a.bowTiming;}if(slot==='death')a.loop=false;assignClip(draft,slot,a);previewActionSlot=slot;if(isIdleSlot(slot)||slot==='bow')choose(a.clipId,a,slot);renderSlots();status('Assigned '+ACTION_SLOTS.find(([s])=>s===slot)[1]+'. Save draft to keep your changes.');}
function renderSlots(){applyTailoredAnimationLabels(draft.clips);const host=$('slots'),spellSlots=$('spellSlots');const opened=new Set([...host.querySelectorAll('details[open]')].map(d=>d.dataset.weapon));host.replaceChildren();spellSlots.replaceChildren();const groups=new Map();for(const [key,label] of WEAPON_ACTIONS){const group=document.createElement('details');group.dataset.weapon=key;group.open=opened.has(key);const heading=document.createElement('summary');heading.textContent=label;group.append(heading);groups.set(key,group);}for(const [id,label] of ACTION_SLOTS){const box=document.createElement('div');box.className='slot';const assigned=resolveAssignment(draft,id);box.classList.toggle('has-assignment',assigned.source===id&&assigned.assignments.length>0);box.dataset.slot=id;box.tabIndex=0;box.title='Click to preview this action';const previewSlot=run(()=>{if(!model)throw Error('Load a model first.');const resolved=resolveAssignment(draft,id);if(resolved.assignments.length){const a=resolved.assignments[0];choose(a.clipId,a,id);status(resolved.source===id?'Previewing '+label:'Previewing '+resolved.source+' fallback for '+label);}else{managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();playing=false;current=null;previewAssignment=null;restoreLoadedPose();model.updateMatrixWorld(true);$('preview').textContent=label+' — missing animation (bind / T-pose)';}});const magic=['cast','aim-fire-spell'].includes(id);if(magic){box.title='Assign a casting animation';const select=document.createElement('select');select.setAttribute('aria-label',label+' animation clip');select.append(new Option('Choose animation clip…',''),...draft.clips.map(c=>new Option(c.name,c.id)));select.value=selected;select.onchange=run(()=>choose(select.value));box.append(select);}box.onclick=e=>{if(!magic&&!e.target.closest('button,input,select'))previewSlot(e);};box.onkeydown=e=>{if(!magic&&e.target===box&&(e.key==='Enter'||e.key===' ')){e.preventDefault();previewSlot(e);}};const title=document.createElement('strong');title.textContent=label;box.append(title);box.ondragover=e=>{e.preventDefault();box.classList.add('over');};box.ondragleave=()=>box.classList.remove('over');box.ondrop=run(e=>{e.preventDefault();box.classList.remove('over');assign(id,e.dataTransfer.getData('application/x-workshop-clip'));});for(const [i,a] of (draft.assignments[id]||[]).entries()){const row=document.createElement('div');row.className='assignment';const label=document.createElement('span');label.textContent=(draft.clips.find(c=>c.id===a.clipId)?.name||'Missing clip')+(a.mode==='pose'?` · frozen at ${a.start.toFixed(2)} s`:` · ${a.start.toFixed(2)}–${a.end.toFixed(2)} s`);const preview=document.createElement('button');preview.textContent='Preview';preview.onclick=run(()=>choose(a.clipId,a,id));const remove=document.createElement('button');remove.textContent='Remove';remove.onclick=()=>{draft.assignments[id].splice(i,1);renderSlots();update();prepareArrowPreview().catch(e=>status(e.message,true));};if(magic)row.append(label,remove);else row.append(label,preview,remove);box.append(row);}if(!draft.assignments[id]?.length){const resolved=resolveAssignment(draft,id),note=document.createElement('p');note.textContent=resolved.source==='t-pose'?'Missing animation — T-pose':'Fallback: '+ACTION_SLOTS.find(([slot])=>slot===resolved.source)?.[1];box.append(note);}const b=document.createElement('button');b.textContent=isIdleSlot(id)?'Assign idle / capture pose':id==='death'?'+ Add selected variation':'Assign selected';b.onclick=run(()=>assign(id));box.append(b);const group=groups.get(id.replace(/-(idle|move)$/,''));if(group){if(box.classList.contains('has-assignment'))group.classList.add('has-assignment');if(!group.isConnected)host.append(group);group.append(box);}else(magic?spellSlots:host).append(box);}}
const inventoryLocations=[['off-hand','Left Hand'],['main-hand','Right Hand'],['back','On Back'],['inventory','In Inventory']];
function renderInventory(){const host=$('inventoryItems');host.replaceChildren();if(!draft.inventoryItems?.length){const empty=document.createElement('p');empty.textContent='No items yet. Add items from the catalog on the left.';host.append(empty);}for(const [i,item] of (draft.inventoryItems||[]).entries()){const row=document.createElement('div');row.className='slot';const title=document.createElement('strong');title.textContent=(ITEM_CATALOG[item.id]?.name||item.id)+' �— '+item.quantity;const label=document.createElement('label');label.textContent='Starting location';const location=document.createElement('select');location.replaceChildren(...inventoryLocations.map(([id,name])=>new Option(name,id)));location.value=item.location||'back';location.onchange=()=>{const chosen=location.value;const hands=(where,id)=>['main-hand','off-hand'].includes(where)&&ITEM_CATALOG[id]?.rules?.handsRequired===2?['main-hand','off-hand']:[where];if(['main-hand','off-hand'].includes(chosen)&&draft.inventoryItems.some((other,j)=>j!==i&&hands(other.location,other.id).some(h=>hands(chosen,item.id).includes(h)))){status('That hand is already occupied. Move its current item first.',true);location.value=item.location||'back';return;}item.location=chosen;update();};label.append(location);const remove=document.createElement('button');remove.textContent='Remove';remove.onclick=()=>{draft.inventoryItems.splice(i,1);renderInventory();update();};row.append(title,label,remove);host.append(row);}}
$('inventoryItem').replaceChildren(...Object.values(ITEM_CATALOG).map(i=>new Option(i.name,i.id)));
$('addInventory').onclick=run(()=>{const id=$('inventoryItem').value,quantity=Number($('inventoryCount').value);if(!ITEM_CATALOG[id]||!Number.isInteger(quantity)||quantity<1||quantity>9999)throw Error('Choose an item and a quantity from 1 to 9999.');draft.inventoryItems||=[];const existing=draft.inventoryItems.find(i=>i.id===id);if(existing){if(existing.quantity+quantity>9999)throw Error('Maximum quantity is 9999.');existing.quantity+=quantity;}else draft.inventoryItems.push({id,quantity,location:'back'});renderInventory();update();});
const classLabel=id=>id.charAt(0).toUpperCase()+id.slice(1);
function renderClasses(){const host=$('classAssignments');host.replaceChildren();$('templateType').value=draft.templateType||'mob';for(const [i,c] of (draft.classes||[]).entries()){const row=document.createElement('div');row.className='slot';const label=document.createElement('label');label.textContent=classLabel(c.id)+' level';const level=document.createElement('input');level.type='number';level.min=1;level.max=40;level.step=1;level.value=c.level;level.oninput=()=>{c.level=Number(level.value);update();};label.append(level);const remove=document.createElement('button');remove.textContent='Remove';remove.onclick=()=>{draft.classes.splice(i,1);renderClasses();update();};row.append(label,remove);host.append(row);}}
$('classChoice').replaceChildren(...WORKSHOP_CLASSES.map(id=>new Option(classLabel(id),id)));
$('addClass').onclick=()=>{draft.classes||=[];const id=$('classChoice').value;if(draft.classes.some(c=>c.id===id)){status('That class is already assigned.',true);return;}draft.classes.push({id,level:1});renderClasses();update();};
$('templateType').onchange=()=>{draft.templateType=$('templateType').value;update();};
function update(){syncAnimationEquipment();flailPanel?.refresh().catch(e=>status(e.message,true));racePanel?.refresh();hpPanel?.refresh();creaturePanel.refresh();const checks=readiness(draft),count=checks.filter(c=>c.ok).length;$('progress').textContent=`${count} / ${checks.length} checks ready`;$('back').disabled=draft.step===0;$('next').hidden=draft.step===MODULES.length-1;$('next').textContent='Next: '+(MODULES[draft.step+1]?.[1]||'')+' →';$('export').disabled=checks.some(c=>!c.ok);$('reviewChecks').replaceChildren(...checks.map(c=>{const li=document.createElement('li');li.textContent=(c.ok?'✓ ':'�—� ')+c.label;li.className=c.ok?'ok':'missing';return li;}));$('summary').textContent=`${draft.name}\nRace: ${$('raceId').selectedOptions[0]?.textContent||draft.raceId} · Gender: ${draft.gender} · Morale: ${draft.stats.morale}\nType: ${draft.templateType==='character'?'Character':'MOB'}\nClasses: ${(draft.classes||[]).map(c=>classLabel(c.id)+' '+c.level).join(' / ')||'Unclassed'}\n${draft.model?.label||'No model'}\nHeight: ${imperialHeight().feet} ft ${imperialHeight().inches} in\n${draft.clips.length} animation clips\n${draft.assignments.death?.length||0} death variations\n\nMain: ${draft.equipment.main}\nOff hand: ${draft.equipment.off}\nShield: ${draft.equipment.shield}\nInventory: ${(draft.inventoryItems||[]).map(i=>(ITEM_CATALOG[i.id]?.name||i.id)+" �— "+i.quantity+" ["+(i.location||"packed")+"]").join(", ")||"None"}\nArmor: ${draft.equipment.armor||'None'}\n\n${draft.stats.species} · HP ${draft.stats.hp} · AC ${draft.stats.ac}\n\nCombat deployment: ${workshopRuntimeSupport(draft).ready?'Ready for repository publication':'Needs attention'}\n${workshopRuntimeSupport(draft).reasons.map(reason=>'• '+reason).join('\n')}\n${creatureIssues(draft).warnings.join('\n')}`;}
function step(n){draft.step=Math.max(0,Math.min(MODULES.length-1,n));const id=MODULES[draft.step][0];const noPreview=['loadout','spells'].includes(id);$('center').hidden=noPreview;document.querySelector('main').classList.toggle('without-preview',noPreview);document.querySelectorAll('[data-module]').forEach(e=>e.hidden=e.dataset.module!==id);[...$('steps').children].forEach((b,i)=>{if(i===draft.step)b.setAttribute('aria-current','step');else b.removeAttribute('aria-current');});update();fitTool.refresh();}
for(const [i,[id,label]] of MODULES.entries()){const b=document.createElement('button');b.textContent=label;b.onclick=()=>step(i);$('steps').append(b);}
$('next').onclick=()=>{if(draft.step===0&&!draft.model){status('Load a model before continuing.',true);return;}step(draft.step+1);};$('back').onclick=()=>step(draft.step-1);
$('load').onclick=run(async()=>{const entry=models.find(m=>m.id===$('models').value);if(!entry)throw Error('Choose a repository model.');status('Loading '+entry.label+'…');const response=await fetch(new URL(entry.file,root));if(!response.ok)throw Error('Model download failed: '+response.status);await installModel(await response.arrayBuffer(),{id:entry.id,file:entry.file.split('/').pop(),path:entry.file,label:entry.label});});
$('modelFile').onchange=run(async e=>{const f=e.target.files[0];if(f)await installModel(await f.arrayBuffer(),{id:'imported-'+crypto.randomUUID(),file:f.name,label:f.name});e.target.value='';});
async function importAnimations(data,name,options={}){if(!model)throw Error('Load a model first.');managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();playing=false;model.updateMatrixWorld(true);const source=await parseModel(data,name);try{let hasSkin=false;source.scene.traverse(o=>{if(o.isSkinnedMesh)hasSkin=true;});if(options.restoreSkinBindPose&&hasSkin)restoreAnimationSkinBindPose(THREE,source.scene);const clips=prepareStudioAnimations(source.animations||[]);if(!clips.length)throw Error(name+' has no animations.');for(const clip of clips){const result=retargetHumanoidClip(THREE,clip,source.scene,model,options.label||clip.name,{mode:options.retargetMode||'world-bind-delta',hipTranslation:'scaled-world-y'});const added=addClip(result);if(options.actionProfiles)added.actionProfiles=[...options.actionProfiles];}}finally{dispose(source.scene);}renderClips();}
$('animationFile').onchange=run(async e=>{for(const f of e.target.files)await importAnimations(await f.arrayBuffer(),f.name);e.target.value='';status('Imported animations. Select one to preview, then assign it.');});
$('builtins').onclick=run(async()=>{if(!model)throw Error('Load a model first.');const r=await fetch('data/animation-library-sources.json',{cache:'no-store'});if(!r.ok)throw Error('Animation catalog failed.');const catalog=await r.json();for(const entry of [...catalog.animations,{label:"Sword And Shield Run",file:"assets/animations/locomotion/sword-shield-run.fbx",restoreSkinBindPose:true,retargetMode:"anatomical-aim"},{label:"Walking",file:"assets/animations/locomotion/walking-test.fbx",restoreSkinBindPose:true,retargetMode:"anatomical-aim"}]){if(draft.clips.some(c=>c.name===entry.label))continue;status('Loading animation: '+entry.label+'…');const response=await fetch(entry.file);if(!response.ok)throw Error(entry.label+' failed: '+response.status);await importAnimations(await response.arrayBuffer(),entry.file,entry);}status('Shared animation library loaded. Drag clips into action slots.');});
$('search').oninput=renderClips;$('range').onclick=run(playRange);$('play').onclick=run(()=>{if(!current)playRange();else playing=!playing;});$('restart').onclick=run(playRange);$('time').oninput=()=>{if(current){managers.main.restoreConstraints();handPose.restore();playing=false;current.paused=false;current.enabled=true;current.time=Number($('time').value);mixer.update(0);$('clock').textContent=current.time.toFixed(2)+' s';}};
$('front').onclick=()=>{camera.position.set(0,draft.height*.6,draft.height*2.8);controls.update();};$('side').onclick=()=>{camera.position.set(draft.height*2.8,draft.height*.6,0);controls.update();};$('fit').onclick=fit;
function imperialHeight(){const total=Math.round(draft.height/.0254*10)/10;return {feet:Math.floor(total/12),inches:Math.round(total%12*10)/10};}
$('modelUpAxis').onchange=run(()=>{
 draft.modelUpAxis=$('modelUpAxis').value;draft.checks.ground=false;$('ground').checked=false;
 if(!model)return;
 managers.main.restoreConstraints();handPose.restore();mixer.stopAllAction();playing=false;current=null;previewAssignment=null;
 restoreLoadedPose();holder.scale.setScalar(1);holder.position.set(0,0,0);applyModelUpAxis(THREE,holder,draft.modelUpAxis);holder.updateMatrixWorld(true);
 baseHeight=new THREE.Box3().setFromObject(model,true).getSize(new THREE.Vector3()).y;groundModel();fit();status('Model up axis updated. Review ground alignment and animation previews.');
});
$('heightFeet').onchange=$('heightInches').onchange=run(()=>{const feet=Number($('heightFeet').value),inches=Number($('heightInches').value),h=(feet*12+inches)*.0254;if(!Number.isInteger(feet)||feet<0||inches<0||inches>=12||h<.2||h>15||!Number.isFinite(h))throw Error('Enter feet and inches (0–11.9), with total height between 8 inches and 49 ft 2.5 inches.');draft.height=h;draft.checks.ground=false;$('ground').checked=false;if(model){mixer.stopAllAction();playing=false;groundModel();fit();}});
$('name').oninput=()=>{draft.name=$('name').value;update();};for(const id of ['ground','equipment'])$(id).onchange=()=>{draft.checks[id]=$(id).checked;update();};
function options(id,items){$(id).replaceChildren(new Option('None',id==='armor'||id==='ammo'?'':'none'),...items.map(i=>new Option(i.label||i.name,i.id)));}
options('backItem',[{id:'auto',label:'Automatic bow quiver'},...BACK_ITEMS]);
$('backItem').onchange=run(async()=>{migrateFits(draft);draft.equipment.back=$('backItem').value;delete draft.equipment.grips.back;draft.checks.equipment=false;$('equipment').checked=false;$('gripSlot').value='back';await loadEquipment();status('Back item updated. Preview animations and save the draft to keep its fit.');});
options('main',STUDIO_WEAPONS);options('off',STUDIO_OFF_HAND_WEAPONS);options('shield',STUDIO_SHIELDS);options('armor',Object.values(ITEM_CATALOG).filter(i=>i.category==='armor'));options('ammo',[{id:'arrows',name:'Arrows'},{id:'bolt-light',name:'Light crossbow bolts'},{id:'bolt-heavy',name:'Heavy crossbow bolts'},{id:'sling-bullet',name:'Sling bullets'},{id:'sling-stone',name:'Sling stones'}]);
for(const slot of ['main','off','shield'])$(slot).onchange=run(async()=>{const value=$(slot).value;const main=STUDIO_WEAPONS.find(w=>w.id===(slot==='main'?value:draft.equipment.main));if(main?.handsRequired===2&&((slot==='off'||slot==='shield')?value!=='none':draft.equipment.off!=='none'||draft.equipment.shield!=='none')){$(slot).value=draft.equipment[slot];throw Error('A two-handed weapon needs both hands. Clear off hand and shield first.');}if(slot==='off'&&value!=='none'&&draft.equipment.shield!=='none'||slot==='shield'&&value!=='none'&&draft.equipment.off!=='none'){$(slot).value=draft.equipment[slot];throw Error('Off-hand weapon and shield cannot occupy the same hand.');}migrateFits(draft);draft.equipment[slot]=value;$('gripSlot').value=slot;delete draft.equipment.grips[slot];draft.checks.equipment=false;$('equipment').checked=false;await loadEquipment();status('Loadout updated. Preview animations to review its fit.');});
const animationEquipment=document.createElement('div');animationEquipment.className='row';
for(const [slot,title] of [['main','Preview weapon'],['off','Off-hand weapon'],['shield','Shield']]){const label=document.createElement('label');label.textContent=title;const select=document.createElement('select');select.id='animationEquipment-'+slot;select.innerHTML=$(slot).innerHTML;select.value=draft.equipment[slot];select.onchange=async()=>{const clipId=selected,a=previewAssignment,actionSlot=previewActionSlot;$(slot).value=select.value;await $(slot).onchange();if(clipId)choose(clipId,a,actionSlot);syncAnimationEquipment();};label.append(select);animationEquipment.append(label);}
const weaponAnimationState=document.createElement('p');weaponAnimationState.id='weaponAnimationState';weaponAnimationState.setAttribute('role','status');animationEquipment.append(weaponAnimationState);$('saveBowTiming').closest('.playback').prepend(animationEquipment);
function syncAnimationEquipment(){for(const slot of ['main','off','shield']){const el=$('animationEquipment-'+slot);if(el)el.value=draft.equipment[slot]||'none';}}
for(const key of ['armor','ammo','quantity','inventory'])$(key).onchange=()=>{draft.equipment[key]=key==='quantity'?Number($(key).value):$(key).value;draft.checks.equipment=false;$('equipment').checked=false;update();};
const gripFields=[['sizePercent','Scale %',25,250,1],...['position','rotation'].flatMap(key=>['X','Y','Z'].map((axis,i)=>[key+i,key+' '+axis,key==='position'?EQUIPMENT_POSITION_LIMITS.min:-180,key==='position'?EQUIPMENT_POSITION_LIMITS.max:180,key==='position'?.005:1]))];
for(const [id,label,min,max,inc] of gripFields){const l=document.createElement('label');l.textContent=label;const input=document.createElement('input');input.type='number';input.id='grip-'+id;input.min=min;input.max=max;input.step=inc;input.onchange=run(async()=>{const slot=$('gripSlot').value,manager=fitManagers[slot],s=manager.snapshot().settings;const value=input.valueAsNumber;if(!Number.isFinite(value)||value<min||value>max){fillGrips(false);throw Error(`${label} must be between ${min} and ${max}. Previous value restored.`);}if(id==='sizePercent')s[id]=value;else s[id.replace(/\d/,'')][Number(id.slice(-1))]=value;await manager.select(s);saveAttachmentFit(slot,manager.snapshot().settings);draft.checks.equipment=false;$('equipment').checked=false;fillGrips();});l.append(input);$('grips').append(l);}
function fillGrips(refresh=true){
 const slot=$('gripSlot').value,bundle=slot==='quiverArrows',back=slot==='back',manager=fitManagers[slot];
 const disabled=(back||bundle)&&!manager.getAttachmentSocket();
 for(const [id] of gripFields)$('grip-'+id).disabled=disabled||(bundle&&id==='sizePercent');
 $('saveHandFit').disabled=$('clearHandFit').disabled=!['main','off'].includes(slot);
 const s=manager.snapshot().settings;
 for(const [id] of gripFields)$('grip-'+id).value=id==='sizePercent'?(s[id]??100):s[id.replace(/\d/,'')]?.[Number(id.slice(-1))]??0;
 const arrows=fitManagers.quiverArrows.snapshot().settings,enabled=!!model&&((draft.equipment.back??'auto')==='auto'||BACK_ITEMS.some(item=>item.id===draft.equipment.back&&item.holdsArrows));
 for(const [id,key] of quiverFields){$(id).value=arrows[key];$(id).disabled=!enabled;}
 $('editQuiverArrows').disabled=!enabled;
 if(refresh)fitTool.refresh();
}
const quiverFields=[['quiverArrowWidth','widthPercent'],['quiverArrowCount','count'],['quiverArrowSpacing','spacingPercent']];
for(const [id,key] of quiverFields)$(id).onchange=run(async()=>{
 const s=fitManagers.quiverArrows.snapshot().settings;s[key]=$(id).valueAsNumber;
 await fitManagers.quiverArrows.select(s);saveAttachmentFit('quiverArrows',s);
 draft.checks.equipment=false;$('equipment').checked=false;
});
$('editQuiverArrows').onclick=()=>{$('gripSlot').value='quiverArrows';fillGrips();};
$('gripSlot').onchange=()=>fillGrips();
$('resetGrip').onclick=run(async()=>{
 const slot=$('gripSlot').value;
 if(slot==='quiverArrows'){const settings=normalizeQuiverArrows();await fitManagers.quiverArrows.select(settings);saveAttachmentFit(slot,settings);draft.checks.equipment=false;$('equipment').checked=false;}
 else{resetFit(draft,slot);await loadEquipment();}
});
const statLabels={ac:'Base / manual armor class',thaco:'THAC0',move:'Movement',xp:'XP',str:'Strength',dex:'Dexterity',con:'Constitution',int:'Intelligence',wis:'Wisdom',cha:'Charisma'};
for(const [id,label] of Object.entries(statLabels)){const l=document.createElement('label');l.textContent=label;const input=document.createElement('input');input.id=id;input.type='number';input.value=draft.stats[id];input.oninput=()=>{draft.stats[id]=Number(input.value);update();};l.append(input);$('statFields').append(l);}for(const id of ['species','abilities','notes'])$(id).oninput=()=>{draft.stats[id]=$(id).value;update();};
const weaponLoadoutPanel=createWeaponLoadoutPanel({getDraft:()=>draft,changed:update});
const creaturePanel=createCreaturePanel({getDraft:()=>draft,changed:update});
racePanel=createWorkshopRacePanel({host:$('raceFields'),getDraft:()=>draft,changed:update});
hpPanel=createHitPointPanel({host:$('hitPointFields'),getDraft:()=>draft,changed:update});
let dbPromise;
function storage(mode,fn){dbPromise||=new Promise((resolve,reject)=>{const r=indexedDB.open('mob-workshop:'+root.pathname,1);r.onupgradeneeded=()=>r.result.createObjectStore('drafts');r.onsuccess=()=>resolve(r.result);r.onerror=()=>reject(r.error);});return dbPromise.then(db=>new Promise((resolve,reject)=>{const tx=db.transaction('drafts',mode),r=fn(tx.objectStore('drafts'));tx.oncomplete=()=>resolve(r.result);tx.onerror=()=>reject(tx.error);tx.onabort=()=>reject(tx.error);}));}

function refreshModelAppearance(){
 const a=normalizeModelAppearance(draft.modelAppearance);
 for(const key of ['hue','contrast','brightness']){
  const value=key==='hue'?a[key]:Math.round(a[key]*100);
  $('appearance-'+key).value=value;
  $('appearance-'+key+'-value').textContent=value+(key==='hue'?'°':'%');
 }
 setModelAppearance(model,a,{preview:true});
}
for(const key of ['hue','contrast','brightness'])$('appearance-'+key).oninput=()=>{
 const value=Number($('appearance-'+key).value);
 draft.modelAppearance={...normalizeModelAppearance(draft.modelAppearance),[key]:key==='hue'?value:value/100};
 refreshModelAppearance();
};
$('appearance-reset').onclick=()=>{draft.modelAppearance=normalizeModelAppearance();refreshModelAppearance();};

function fill(){weaponLoadoutPanel.render();refreshModelAppearance();racePanel?.refresh();$('backItem').value=draft.equipment.back??'auto';$('modelUpAxis').value=draft.modelUpAxis||'Y';creaturePanel.render();renderClasses();$('name').value=draft.name;const height=imperialHeight();$('heightFeet').value=height.feet;$('heightInches').value=height.inches;for(const id of Object.keys(draft.stats))if($(id))$(id).value=draft.stats[id];for(const id of ['main','off','shield','armor','ammo','quantity','inventory'])$(id).value=draft.equipment[id];for(const id of ['ground','equipment'])$(id).checked=draft.checks[id];renderInventory();renderClips();renderSlots();step(draft.step);}
$('save').onclick=run(async()=>{const value={draft:structuredClone(draft),files,savedAt:Date.now()},id=draft.publishedSource?.id;await storage('readwrite',s=>{if(id)s.put(value,editingDraftKey(id));return s.put(value,'current');});status(id?'Local edits saved for '+draft.name+'. Open for editing will resume them. Export and import to update the game MOB.':'Draft saved in this browser, including the imported model and animation tracks.');});
async function clearModelPreview(){
 arrowPreview.reset();previewAssignment=null;
 fitTool.detach();managers.main.restoreConstraints();handPose.restore();contactMarker.removeFromParent();
 for(const manager of Object.values(managers))await manager.setModel(null,{});
 mixer?.stopAllAction();if(model){mixer?.uncacheRoot(model);holder.remove(model);dispose(model);}
 model=null;mixer=null;current=null;playing=false;selected='';baseHeight=1;
 holder.scale.setScalar(1);holder.position.set(0,0,0);handPose.bind(null);
 handInfo={hand:null,fingers:[]};handAvailability();$('empty').hidden=false;
}
async function restore(value){
 const incoming=validateWorkshopProject(value),old={draft,files};
 await migrateSavedFlailBakes(incoming.draft,resolveAssignment);
 draft=incoming.draft;files=incoming.files;
 try{if(draft.model)await installModel(files['model.bin'],draft.model,true);else await clearModelPreview();fill();status('Workshop draft restored.');}
 catch(error){
  draft=old.draft;files=old.files;
  try{if(draft.model)await installModel(files['model.bin'],draft.model,true);else await clearModelPreview();fill();}
  catch(rollback){throw new AggregateError([error,rollback],'Import failed; the previous project data is retained, but its preview could not be restored. Save the draft before reloading.');}
  throw error;
 }
}
$('restore').onclick=run(async()=>{const value=await storage('readonly',s=>s.get('current'));if(!value)throw Error('No saved Workshop draft yet.');if(!confirm('Replace the current open draft with the saved draft?'))return;await restore(value);});
$('export').onclick=run(async()=>{validateWorkshopProject({draft,files});if(readiness(draft).some(c=>!c.ok))throw Error('Complete the readiness checks first.');const bytes=zipSync({'workshop.json':strToU8(JSON.stringify(draft,null,2)),'creature-definition.json':strToU8(JSON.stringify(creatureDefinition(draft),null,2)),'model.bin':new Uint8Array(files['model.bin']),'README.txt':strToU8('MOB Workshop experimental project v1. Import this ZIP in MOB Workshop. model.bin is the original model file; workshop.json records its filename, full animation tracks, clip ranges, loadout, grips and stats. creature-definition.json contains structured creature data and deployment limitations. Publish from the repository with: node scripts/publish-workshop-unit.mjs <this-project.zip> <stable-unit-id>. Publication validates runtime support, saves the source project and model, and registers the unit in data/mob-library.json. Unsupported rules are rejected rather than discarded. The ZIP alone is not a deployment.\n')},{level:1});const url=URL.createObjectURL(new Blob([bytes],{type:'application/zip'})),a=document.createElement('a');a.href=url;a.download=(draft.name.replace(/[^a-z0-9-]+/gi,'-')||'mob')+'-workshop.zip';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);status('Exported portable Workshop project. Production MOBs are unchanged.');});
$('import').onchange=run(async e=>{const file=e.target.files[0];if(!file)return;if(file.size>150*1024*1024)throw Error('Project exceeds 150 MB.');if(!confirm('Replace the open draft with this Workshop project?'))return;const content=unzipSync(new Uint8Array(await file.arrayBuffer()));if(!content['workshop.json'])throw Error('No workshop.json found.');await restore({draft:JSON.parse(strFromU8(content['workshop.json'])),files:{'model.bin':content['model.bin']?.slice().buffer}});e.target.value='';});
window.addEventListener('beforeunload',e=>{if(draft.model){e.preventDefault();e.returnValue='';}});
try{const response=await fetch('data/studio-models.json');if(!response.ok)throw Error('Model catalog failed.');const catalog=await response.json();models=catalog.models.filter(m=>!catalog.studioModelIds||catalog.studioModelIds.includes(m.id));$('models').append(...models.map(m=>new Option(m.label,m.id)));modelGallery=createModelGallery({entries:models,parseModel,root,getSelected:()=>$('models').value,onSelect:id=>{$('models').value=id;}});$('models').onchange=()=>modelGallery.refresh();$('galleryLoad').onclick=()=>$('load').click();fill();}catch(e){status(e.message,true);}


$('saveHandFit').onclick=run(()=>{const slot=$('gripSlot').value;if(!['main','off'].includes(slot))throw Error('Select a hand weapon to reuse a hand fit.');if(!managers[slot].getAttachmentSocket()||!fitBaselines[slot])throw Error('Choose a weapon first.');draft.equipment.handCalibrations??={};draft.equipment.handCalibrations[slot]=captureHandCalibration(THREE,fitBaselines[slot],managers[slot].snapshot().settings);$('handFitStatus').textContent='Saved for this model. Newly selected weapons in this hand will reuse this fit; preview their animations to check it.';status('Reusable hand fit saved with this Workshop project.');});
$('clearHandFit').onclick=run(async()=>{const slot=$('gripSlot').value;delete draft.equipment.handCalibrations?.[slot];resetFit(draft,slot);draft.checks.equipment=false;$('equipment').checked=false;await loadEquipment();$('handFitStatus').textContent='Reusable fit reset for this hand. Catalog grip restored.';});


function syncPublishedMobControls(){
 $('openPublishedMob').disabled=busy||!publishedMobs.some(entry=>entry.id===$('publishedMob').value);
}
async function refreshPublishedMobs(){
 const selected=$('publishedMob').value;
 $('publishedMobHelp').textContent='Loading published Workshop MOBs…';
 try{
  const entries=await listPublishedWorkshopMobs({root});publishedMobs=entries;
  $('publishedMob').replaceChildren(new Option(entries.length?'Choose an existing Workshop MOB…':'No published Workshop MOBs yet',''),...entries.map(entry=>new Option(entry.label,entry.id)));
  if(entries.some(entry=>entry.id===selected))$('publishedMob').value=selected;
  $('publishedMobHelp').textContent=entries.length?'Resumes saved local edits when checked. Uncheck to open the published game version.':'Published Workshop MOBs will appear here. You can also import a saved Workshop ZIP.';
 }catch(error){$('publishedMobHelp').textContent='Could not load the MOB list. Use Refresh list to try again.';throw error;}
 finally{syncPublishedMobControls();}
}
async function openSelectedPublishedMob(){
 const entry=publishedMobs.find(value=>value.id===$('publishedMob').value);
 if(!entry)throw Error('Choose a published Workshop MOB first.');
 if(draft.model&&!confirm('Replace the open draft with '+entry.label+'? Save the current draft first if you want to keep its changes.'))return;
 status('Loading '+entry.label+' for editing…');
 // Download, checksum and validate before touching the open project. restore()
 // also rolls back the existing draft if model/animation binding fails.
 let local=null;
 if($('resumeMobDraft').checked){const candidates=await Promise.all([storage('readonly',s=>s.get('current')),storage('readonly',s=>s.get(editingDraftKey(entry.id)))]);local=chooseEditingDraft(entry,...candidates);}
 const project=local||await openPublishedWorkshopMob(entry,{root});
 await restore(project);
 const idle=draft.assignments.idle?.[0];if(idle)choose(idle.clipId,idle);
 step(0);status(local?'Opened saved local edits for '+draft.name+'. Equipment fits and other saved changes restored.':'Opened published '+draft.name+' for editing. Save draft to retain local edits; export and import to update the game MOB.');
}
$('publishedMob').onchange=syncPublishedMobControls;
$('openPublishedMob').onclick=run(openSelectedPublishedMob);
$('refreshPublishedMobs').onclick=run(refreshPublishedMobs);
refreshPublishedMobs().catch(error=>console.warn('Workshop MOB list:',error));




let referenceFitUndo=null;
$('referenceGrip').onclick=run(async()=>{
 const slot=$('gripSlot').value,manager=managers[slot],weapon=STUDIO_WEAPONS.find(w=>w.id===draft.equipment[slot]);
 managers.main.restoreConstraints();handPose.restore();
 const fit=referenceWeaponFit(THREE,model,weapon,slot);
 if(!fit){$('referenceGripStatus').textContent='Select a 1.0 axe, sword, spear, polearm or longbow on a model with finger bones.';return;}
 referenceFitUndo={model,slot,id:weapon.id,settings:structuredClone(manager.snapshot().settings)};
 await manager.select(fit);saveFit(draft,slot,manager.snapshot().settings);draft.checks.equipment=false;$('equipment').checked=false;fillGrips();update();
 $('referenceGripStatus').textContent='Reference grip applied at 100% physical size. Click Save draft to retain it when reopening this MOB for editing. Export and import to update the game MOB.';
 $('undoReferenceGrip').disabled=false;
});
$('undoReferenceGrip').onclick=run(async()=>{
 const old=referenceFitUndo;
 if(!old||old.model!==model||draft.equipment[old.slot]!==old.id){$('referenceGripStatus').textContent='Return to the same model and weapon before undoing this fit.';return;}
 await managers[old.slot].select(old.settings);saveFit(draft,old.slot,old.settings);referenceFitUndo=null;$('undoReferenceGrip').disabled=true;fillGrips();update();$('referenceGripStatus').textContent='Previous attachment fit restored.';
});

// One explicit authoring action; the existing fit/string/arrow pipeline owns playback.
var bowReferenceUndo=null;
$('bowReferenceSetup').onclick=run(async()=>{
 let c=draft.clips.find(c=>c.id===selected);
 if(!model||!c)throw Error('Select Bow Shoot Sequence first.');
 const entry=libraryMotions.find(e=>e.sourceKey===c.sourceKey),timing=c.referenceBowTiming||entry?.referenceBowTiming;
 if(!timing)throw Error('Select the current Bow Shoot Sequence from Kevin library (Male or Female).');
 const weapon=STUDIO_WEAPONS.find(w=>w.id===draft.equipment.main);
 if(weapon?.id!=='longbow-1'||!managers.main.getArrowPickup())throw Error('Equip 1.0 Longbow in Main hand first.');
 const old={model,id:weapon.id,fit:structuredClone(managers.main.snapshot().settings),bow:structuredClone(draft.assignments.bow||[]),back:draft.equipment.back,backFit:structuredClone(managers.back.snapshot().settings),preview:previewAssignment?structuredClone(previewAssignment):null,selected};
 managers.main.restoreConstraints();handPose.restore();restoreLoadedPose();
 const fit=referenceWeaponFit(THREE,model,weapon,'main');
 if(!fit)throw Error('This model needs supported left-hand finger bones for reference fitting.');
 await managers.main.select(fit);saveFit(draft,'main',managers.main.snapshot().settings);
 if((draft.equipment.back??'auto')==='none'){draft.equipment.back='auto';$('backItem').value='auto';await managers.back.select({item:'auto'});saveFit(draft,'back',managers.back.snapshot().settings);}
 c.referenceBowTiming=structuredClone(timing);
 const a={clipId:c.id,start:0,end:c.duration,speed:1,mode:'animation',loop:false,bowTiming:structuredClone(timing)};
 assignClip(draft,'bow',a);choose(c.id,a);arrowPreview.reset();await prepareArrowPreview();
 bowReferenceUndo=old;$('undoBowReferenceSetup').disabled=false;draft.checks.equipment=false;$('equipment').checked=false;fillGrips();renderSlots();update();
 $('bowReferenceStatus').textContent='Reference bow fit applied. Pickup '+timing.pickup.toFixed(2)+' s · string attaches '+timing.draw.toFixed(2)+' s · release '+timing.release.toFixed(2)+' s. Assigned to Bow. Save draft to keep it.';
});
$('undoBowReferenceSetup').onclick=run(async()=>{
 const old=bowReferenceUndo;if(!old||old.model!==model||draft.equipment.main!==old.id)throw Error('Return to the same model and bow before undoing.');
 await managers.main.select(old.fit);saveFit(draft,'main',old.fit);draft.assignments.bow=old.bow;draft.equipment.back=old.back;$('backItem').value=old.back??'auto';await managers.back.select(old.backFit);saveFit(draft,'back',old.backFit);
 choose(old.selected,old.preview);arrowPreview.reset();await prepareArrowPreview();bowReferenceUndo=null;$('undoBowReferenceSetup').disabled=true;fillGrips();renderSlots();update();$('bowReferenceStatus').textContent='Previous bow fit, assignment and back equipment restored.';
});
