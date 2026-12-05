import {createFramePoseCoordinator,framePoseInputKey} from './combat-frame-pose.mjs';
import {visitCombatMaterials} from './combat-material-bindings.mjs';
import {registerLiveAppearance,snapshotLiveAppearanceMemory} from './combat-live-memory.mjs';
import {createPreparedPoseCache} from './combat-prepared-pose.mjs';
import {createSharedResourceOwner} from './combat-shared-resource-owner.mjs';
import {presentationOwnerFor} from './combat-presentation-owner.mjs';
import {captureUnitPresentation} from './combat-unit-presentation.mjs';
import {usesDirectionalUnitSun,unitSunDirection} from './combat-giant-sun.mjs';
import {createEmbeddedArrowSystem,findEmbeddedArrowHit} from './combat-embedded-arrows.mjs';
import {createArrowModel} from './arrow-model.mjs';
import {createRangedAim,rangedAimWeight} from './combat-ranged-aim.mjs';
import {patchModelAppearanceShader} from './workshop-model-appearance.mjs';
import {settledModelCrop} from './combat-settled-model-crop.mjs';
import {giantDustAge,renderGiantDust} from './combat-giant-dust.mjs';
import {corpseGroundBlend,corpseGroundPoint,cacheCorpseWaterline,cacheStandingWaterline,clearUnitWaterline,standingWaterlineEligible} from './combat-corpse-waterline.mjs?v=standing-fringe1';
import {lightingProfile,LIGHTING_GLSL,bindLightingProfile} from './combat-lighting-profile.mjs';
import {installUnitSnowOcclusion,bindUnitSnowOcclusion,unitSnowGroundMatrix} from './combat-unit-snow-occlusion.mjs?v=waterline467';
import {arrowScaleForFrame} from './arrow-visual-profile.mjs?v=R238C305';
import {hasFlamingSword} from './combat-weapon-flame.mjs?v=R238C299';
import {sampleSnowFootfalls,pressCorpseIntoSnow} from './combat-snow-footprints.mjs?v=giant-snow1';
import {setCorpseSnowWater,renderCorpseSnowLayers,prepareCorpseSnow,updateCorpseSnowMap,registerCorpseSnow,snowAmbientDisplay,corpseSnowTint,corpseSnowOutline} from './combat-corpse-snow.mjs?v=natural-ac1';
import {warmBowMaterials} from './equipment-visual-states.mjs';
import {shadowGeometryFor,registerShadowGeometry,captureShadowGeometry} from './combat-shadow-geometry.mjs';
import {snapshotGpuCaster} from './combat-gpu-casters.mjs';
import {combatPerformance as perf} from './combat-performance.mjs';
import * as THREE from '../assets/vendor/three/three.module.min.js';

// Actual posed geometry, shared by the six facing images and every identical
// appearance. Images remain the bridge to existing pose/equipment selection.
const frames=new WeakMap();
const snowGroundMatrix=new THREE.Matrix4();
const resourceOwner=createSharedResourceOwner();
function trackDirectResources(mesh,{geometry,materials,sharedTextures=false}){
 const textures=new Set(materials.flatMap(m=>Object.values(m).filter(v=>v?.isTexture)));
 const owned=[geometry,shadowGeometryFor(geometry),...materials];
 resourceOwner.track(mesh,{owned:sharedTextures?owned:[...owned,...textures],borrowed:sharedTextures?[...textures]:[]});
}

export function isShieldSurface(object){for(let node=object;node;node=node.parent)if(node.userData?.studioShield||node.userData?.combatShieldSurface||/shield/i.test(node.name||''))return true;return false;}
export function prepareDirectMaterial(m){
  // Retain authored material values; shared controls set the matte bounds.
  m.userData.saturation={value:1};
  bindLightingProfile(m);

  m.onBeforeCompile=shader=>{patchModelAppearanceShader(shader,m);shader.uniforms.unitSaturation=m.userData.saturation;shader.uniforms.apMaterial=m.userData.apMaterial;shader.uniforms.apLight=m.userData.apLight;
    shader.fragmentShader=LIGHTING_GLSL+'uniform float unitSaturation;\n'+shader.fragmentShader.replace('#include <map_fragment>', '#include <map_fragment>\n diffuseColor.rgb=mix(vec3(dot(diffuseColor.rgb,vec3(.2126,.7152,.0722))),diffuseColor.rgb,unitSaturation);').replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\n roughnessFactor=max(apMaterial.x,roughnessFactor);').replace('#include <metalnessmap_fragment>','#include <metalnessmap_fragment>\n metalnessFactor=min(apMaterial.y,metalnessFactor);');
    // Standard, Lambert, Phong and Toon share ReflectedLight, but only
    // Standard declares totalDiffuse. Unlit bow/arrow helpers must retain
    // their authored color instead of receiving a reflected-light treatment.
    if(m.isMeshStandardMaterial||m.isMeshLambertMaterial||m.isMeshPhongMaterial||m.isMeshToonMaterial)
     shader.fragmentShader=shader.fragmentShader.replace('#include <opaque_fragment>','vec3 apTotalDiffuse=reflectedLight.directDiffuse+reflectedLight.indirectDiffuse;\noutgoingLight+=apDiffuse(apTotalDiffuse*apLight.x)-apTotalDiffuse;\n#include <opaque_fragment>');
    if(m.userData.combatShieldSurface){shader.uniforms.shieldNoSpecular={get value(){return globalThis.adventurePartyShieldSpecularTest===false?0:1;}};
     shader.fragmentShader='uniform float shieldNoSpecular;\n'+shader.fragmentShader.replace('#include <lights_fragment_end>','#include <lights_fragment_end>\n reflectedLight.directSpecular*=mix(1.,apMaterial.z,shieldNoSpecular);reflectedLight.indirectSpecular*=mix(1.,apMaterial.z,shieldNoSpecular);');}
  };
  m.customProgramCacheKey=()=>'direct-unit-lighting-389-tone1-'+!!m.userData.combatShieldSurface+'|'+!!m.userData.workshopModelAppearance;
  m.userData.baseColor=m.color.clone();m.userData.baseOpacity=m.opacity;installUnitSnowOcclusion(m);
}
export function restoreDirectMaterials(root){root.traverse(object=>{if(!object.isMesh)return;object.frustumCulled=false;const materials=[object.material].flat();for(const m of materials){if(isShieldSurface(object))m.userData.combatShieldSurface=true;prepareDirectMaterial(m);}const resource={geometry:object.geometry,materials};trackDirectResources(object,resource);});}
export function captureDirectUnit(root,camera,{shareTextures=false}={}){
  const copyTexture=t=>t?(shareTextures?t:t.clone()):null;
  const started=performance.now(),group=new THREE.Group(),inverse=new THREE.Matrix4();
  root.updateMatrixWorld(true);inverse.copy(root.matrixWorld).invert();
  let triangles=0;
  root.traverseVisible(object=>{
    if(!object.isMesh||!object.geometry?.attributes.position)return;
    object.skeleton?.update();
    const geometry=object.geometry.clone(),position=geometry.attributes.position;
    const matrix=new THREE.Matrix4().multiplyMatrices(inverse,object.matrixWorld),p=new THREE.Vector3();
    for(let i=0;i<position.count;i++){object.getVertexPosition(i,p).applyMatrix4(matrix);position.setXYZ(i,p.x,p.y,p.z);}
    geometry.deleteAttribute('skinIndex');geometry.deleteAttribute('skinWeight');geometry.morphAttributes={};
    geometry.computeVertexNormals();geometry.computeBoundingBox();geometry.computeBoundingSphere();
    const shadow=captureShadowGeometry(object,matrix);if(shadow)registerShadowGeometry(geometry,shadow);
    const originals=Array.isArray(object.material)?object.material:[object.material];
    const materials=originals.map(source=>{
      // No captured studio lights or banding: light the original surface now.
      const m=new THREE.MeshStandardMaterial({color:source.color?.clone()||0xffffff,map:copyTexture(source.map),
        alphaMap:copyTexture(source.alphaMap),alphaTest:source.alphaTest||0,side:source.side,
        roughness:Math.max(.65,source.roughness??1),metalness:source.metalness||0,
        transparent:source.transparent,opacity:source.opacity,vertexColors:source.vertexColors});
      for(const key of ['normalMap','roughnessMap','metalnessMap','emissiveMap','aoMap'])if(source[key]){m[key]=copyTexture(source[key]);if(!shareTextures)m[key].needsUpdate=true;}
      if(source.normalScale)m.normalScale.copy(source.normalScale);
      if(source.emissive)m.emissive.copy(source.emissive);
      m.emissiveIntensity=source.emissiveIntensity??1;m.aoMapIntensity=source.aoMapIntensity??1;
      m.visible=source.visible;
      if(!shareTextures){if(m.map)m.map.needsUpdate=true;if(m.alphaMap)m.alphaMap.needsUpdate=true;}
      if(source.userData.workshopModelAppearance)m.userData.workshopModelAppearance=structuredClone(source.userData.workshopModelAppearance);
      m.userData.combatShieldSurface=!!source.userData.combatShieldSurface||isShieldSurface(object);
      prepareDirectMaterial(m);
      return m;
    });
    const mesh=new THREE.Mesh(geometry,Array.isArray(object.material)?materials:materials[0]);
    mesh.userData.embeddedArrow=!!object.userData.embeddedArrow;mesh.userData.combatShieldSurface=isShieldSurface(object);mesh.frustumCulled=false;group.add(mesh);triangles+=(geometry.index?.count||position.count)/3;
    const resource={geometry,materials,sharedTextures:shareTextures};trackDirectResources(mesh,resource);
  });
  camera.updateMatrixWorld(true);
  return {group,camera:camera.clone(),triangles,preparationMs:performance.now()-started};
}
export function setDirectUnit(image,asset,yaw){frames.set(image,{asset,yaw});registerLiveAppearance(asset.group);}
export function directUnitFrame(image){return frames.get(image);}

let embeddedTemplate;
const embeddedArrows=createEmbeddedArrowSystem(()=>{
 if(!embeddedTemplate){embeddedTemplate=createArrowModel(THREE);embeddedTemplate.traverse(o=>{if(o.isMesh){prepareDirectMaterial(o.material);o.frustumCulled=false;o.userData.embeddedArrow=true;}});}
 return embeddedTemplate.clone(true);
});
const arrowImpactViews=new WeakMap();
function embedArrow(entity,impact,preview=false){
 const saved=arrowImpactViews.get(entity);if(!saved||!impact||!entity?.alive)return false;
 const {frame,options,view}=saved,{asset}=sampleDirectPose(frame,entity,undefined,undefined,options.width),camera=asset.camera;
 const groundOptions={...options,y:options.y-(options.stream?.drop||0)};
 const matrix=unitSnowGroundMatrix(camera,groundOptions,view),m=matrix.elements,det=m[0]*m[9]-m[8]*m[1];
 if(Math.abs(det)<1e-10)return false;
 const delta=impact.worldDirection;
 const direction=new THREE.Vector3((m[9]*delta.x-m[8]*delta.y)/det,0,(-m[1]*delta.x+m[0]*delta.y)/det);
 if(direction.lengthSq()<1e-12)return false;
 direction.y=Math.hypot(direction.x,direction.z)*Math.tan(impact.angle||0);direction.normalize();
 const ndc=new THREE.Vector2((impact.point.x-options.x+options.width*options.anchor.x)/options.width*2-1,1-(impact.point.y-options.y+options.height*options.anchor.y)/options.height*2);
 const planned=impact.planned;
 const hit=planned?.entity===entity&&planned.root===asset.group?planned.hit:findEmbeddedArrowHit(asset.group,camera,ndc,direction);
 if(preview){if(!hit)return null;const p=hit.point.clone().project(camera);return {entity,root:asset.group,hit,point:{x:options.x-options.width*options.anchor.x+(p.x+1)*options.width/2,y:options.y-options.height*options.anchor.y+(1-p.y)*options.height/2}};}
 const added=embeddedArrows.add(asset.group,entity,hit,direction,arrowScaleForFrame(camera,options.width)*.8);
 if(added){embeddedArrows.sync(asset.group,entity);options.requestMotionFrame?.();}
 return added;
}
const scene=new THREE.Scene(),ambient=new THREE.HemisphereLight(0xdce8ff,0x655a43,1),sun=new THREE.AmbientLight(0xfff1d7,1),giantSun=new THREE.DirectionalLight(0xfff1d7,0);
const lights=Array.from({length:4},()=>new THREE.PointLight(0xffffff,0));
scene.add(ambient,sun,giantSun,giantSun.target,...lights);
function draw(gpu,image,options){
  const frame=frames.get(image);if(!frame||!gpu?.unitScene)return false;

  const {x,y,width,height,anchor,solar,ambientPercent,outdoor,localLights,opacity=1,saturation=1}=options;
  const burnState=options.entity?.burnReaction,now=performance.now();
  const burnT=burnState?(now-burnState.started)/burnState.duration:2;
  const burn=burnT>=0&&burnT<1?{time:(now-burnState.started)/1000,opacity:Math.min(1,burnT*9,(1-burnT)*3)}:null;
  const weaponFlame=options.equipmentEffects!==false&&hasFlamingSword(options.entity)?{time:now/1000,opacity:opacity*.95,core:.25,scale:Math.max(.5,Math.min(4,height/160))}:null;
  if(weaponFlame)options.requestMotionFrame?.();
  const dustActive=giantDustAge(options.entity,now)!==null;
  if(dustActive)options.requestMotionFrame?.();
  const submit=dustActive?(cb,bounds,burn,weaponFlame)=>gpu.treeScene(cb,{unit:true,bounds,burn,weaponFlame}):gpu.unitScene.bind(gpu);
  let settledBounds=null;
  const cached=options.entity&&settledCorpses.get(options.entity);
  // Animated death and fire retain the generous fallback.
  // Only settled, unmodified geometry can use a cached local box safely.
  if(options.entity?.alive===false&&cached?.source===frame.asset&&cached.started===options.entity.deathPresentationStartedAt&&!options.entity.fireDeath&&!burn&&!weaponFlame&&!dustActive){
    const posed=sampleDirectPose(frame,options.entity,undefined,now,width);
        const camera=posed.asset.camera;camera.updateMatrixWorld(true);
    const factor=options.pixelsPerMetre*(camera.top-camera.bottom)/height/Math.sqrt(1-camera.matrixWorld.elements[6]**2);
    // Four snow-cap coats lift at most .0508 m; include .06 m in every direction
    // to remain conservative under corpse slope, before the shell is prepared.
    const snowPadding=cached.asset.corpseSnow?.value>0&&Number.isFinite(factor)?factor*.06:0;
    settledBounds=settledModelCrop(posed.asset.group,camera,options,snowPadding);
  }
  const owner=presentationOwnerFor(gpu),captured=captureUnitPresentation(options);
  const command={gpu,owner,actor:owner.actor(options.entity),model:owner.model(frame),
    presentation:{data:captured.data,local:{requestMotionFrame:captured.local.requestMotionFrame}},now,weaponFlame};
  const result=submit((renderer,view)=>executeDirectUnitCommand(command,renderer,view),settledBounds||((dustActive||options.entity?.alive===false||options.entity?.treeInteraction||options.entity?.carriedTreeLog||options.entity?.carriedBoulder)?{x:x-width*(anchor.x+1),y:y-height*(anchor.y+1),width:width*3,height:height*3}:{x:x-width*anchor.x,y:y-height*anchor.y,width,height}),burn,weaponFlame,settledCorpseImage(frame,{...options,waterSurfaceRevision:[gpu.unitWaterSurface?.revision,gpu.unitWaterSurface?.level,options.stream?.depth],snowSurfaceRevision:gpu.unitSnowSurface?gpu.unitSnowRevision:null}));
  return result===true;
}
// Main-thread resource owner. Only presentation.data is transferable; actor/rig
// ownership and side effects remain local until their worker protocol is defined.
const preparedPoses=createPreparedPoseCache();
const framePoses=createFramePoseCoordinator({sample:sampleDirectPose,count:name=>perf.count(name)});
function framePoseEligible(frame,entity){return globalThis.adventurePartyFramePosePilot!==false&&globalThis.adventurePartyReusePreparedPoses!==false&&perf.frame>0&&entity?.alive&&frame?.asset.framePosePilot&&frame.asset.preparedPoseSafe&&!embeddedArrows.revision(entity)&&!entity.treeInteraction&&!entity.carriedTreeLog&&!entity.carriedBoulder;}
function useFramePose(frame,entity,width,seconds,consume){
 seconds??=entity.walkPresentation?.seconds;
 return framePoses.use(entity,frame,width,perf.frame,framePoseInputKey(entity,seconds,globalThis.adventurePartyUnitViewYawOffset?.()||0),seconds,consume);
}

function executeDirectUnitCommand(command,renderer,view){
 const frame=command.owner.resolve(command.model,'model'),entity=command.owner.resolve(command.actor,'actor');
 const render=pose=>executePreparedUnitCommand(command,renderer,view,pose);
 if(framePoseEligible(frame,entity))return useFramePose(frame,entity,command.presentation.data.width,command.presentation.data.walkSeconds,render);
 if(globalThis.adventurePartyReusePreparedPoses===false||!frame?.asset.preparedPoseSafe||embeddedArrows.revision(entity))return render(null);
 return preparedPoses.use(entity,frame,command.presentation.data.width,perf.frame,render,command.presentation.data.walkSeconds);
}
function executePreparedUnitCommand(command,renderer,view,preparedPose){
 const {gpu,owner,actor,model,presentation,now,weaponFlame}=command;
 const frame=owner.resolve(model,'model'),entity=owner.resolve(actor,'actor');
 if(!frame||(actor&&!entity))return false;
 const handlers={
  motion:()=>presentation.local.requestMotionFrame?.(),
  groundRig:unit=>gpu.trackGroundFootfalls?.(unit),
  groundFootfall:(unit,point)=>gpu.groundFootfall?.(unit,point.x,point.y),
  bowRelease:(unit,point)=>{if(unit)unit.bowReleaseScreenPoint=point;}
 };
 // Apply synchronously in the existing order. The message itself contains no
 // callbacks or live objects; an asynchronous transport is not enabled yet.
 const emit=(type,payload=null)=>owner.receive(owner.event(actor,type,payload),handlers);
 const options={...presentation.data,entity,requestMotionFrame:()=>emit('motion')};
 const {x,y,width,height,anchor,solar,ambientPercent,outdoor,localLights,opacity=1,saturation=1}=options;

    // Shared rigs must be sampled when the batch executes, not when queued.
    const {asset,yaw,animating}=preparedPose||sampleDirectPose(frame,options.entity,options.walkSeconds,undefined,width);
    if(preparedPose)perf.count('preparedBodyPoseReuses');
    asset.captureBoulder?.(options.entity,options);
    let transformsChanged=!!asset.captureBoulder;
    if(animating)options.requestMotionFrame?.();
    setCorpseSnowWater(asset.corpseSnow,options.stream?.water||0);
    if(asset.corpseSnow?.value>0&&!asset.corpseSnowPrepared){
      perf.measure('corpseSnowBake',()=>prepareCorpseSnow(asset.group,options.entity,asset.corpseSnow));asset.corpseSnowPrepared=true;
      transformsChanged=true;
      asset.group.traverse(mesh=>{if(!mesh.userData.corpseSnowShell)return;const resource={geometry:mesh.geometry,materials:[mesh.material],sharedTextures:true};trackDirectResources(mesh,resource);});
    }
    if(asset.corpseSnowPrepared)updateCorpseSnowMap(asset.corpseSnow);
    const camera=asset.drawCamera||(asset.drawCamera=asset.camera.clone()),original=asset.camera;
    original.updateMatrixWorld(true); // Workshop cameras are captured without a prior renderer update.
    const scaleX=width*view.zoom/(original.right-original.left),scaleY=height*view.zoom/(original.top-original.bottom);
    const left=(x-width*anchor.x)*view.zoom+view.anchor.x*(1-view.zoom);
    const top=(y-height*anchor.y)*view.zoom+view.anchor.y*(1-view.zoom);
    camera.left=original.left-(left-(view.crop?.x||0))/scaleX;camera.right=camera.left+(view.crop?.width||view.width)/scaleX;
    camera.top=original.top+(top-(view.crop?.y||0))/scaleY;camera.bottom=camera.top-(view.crop?.height||view.height)/scaleY;camera.updateProjectionMatrix();
    const profile=lightingProfile(options.lightingProfile);
    const rotation=options.rotation||0,c=Math.cos(rotation),s=Math.sin(rotation);
    // Experimental uniform solar fill on units only; local point lights remain directional.
    const directionalSun=usesDirectionalUnitSun(options.entity),sunPower=outdoor?2.2*(solar?.daylight??1)*profile.sun:0;
    sun.intensity=directionalSun?0:sunPower;giantSun.intensity=directionalSun?sunPower:0;
    giantSun.position.set(...unitSunDirection(solar,rotation)).normalize().multiplyScalar(100);
    ambient.intensity=Math.max(.015,ambientPercent/100*(outdoor?(solar?.sky??1):1)*.65*profile.sky);
    // Units/metre are derived from the same captured frame and standing height
    // used by sprites; light coordinates are supplied in physical metres.
    const factor=options.pixelsPerMetre*(original.top-original.bottom)/height/Math.sqrt(1-original.matrixWorld.elements[6]**2);
    lights.forEach((light,i)=>{const source=localLights[i];light.intensity=0;if(!source)return;
      const [lx,ly,lz]=source.position;light.position.set((c*lx-s*lz)*factor,ly*factor,(s*lx+c*lz)*factor);
      light.color.setRGB(...source.color,profile.linearLightColors?THREE.SRGBColorSpace:THREE.LinearSRGBColorSpace);light.distance=source.range*factor;light.decay=2;light.intensity=source.intensity*factor*factor*profile.local;
    });
    // sampleDirectPose already updated the rig; only later mutations need another traversal.
    if(transformsChanged||globalThis.adventurePartyReusePoseTransforms===false)asset.group.updateMatrixWorld(true);
    else perf.count('bodyTransformTraversalsReused');
    if(weaponFlame){weaponFlame.root=asset.group;weaponFlame.camera=camera;}
    sampleSnowFootfalls(asset.group,options.entity,{...options,y:options.y-(options.stream?.drop||0),poseSeconds:modelPoseSeconds(now/1000),modelUnitsPerMetre:factor,onGroundRig:()=>emit('groundRig'),onGroundFootfall:(x,y)=>emit('groundFootfall',{x,y})},view,original);
    asset.group.traverse(node=>{
      if(!node.userData.drawnArrow||!node.visible||!options.entity)return;
      const tip=node.localToWorld(new THREE.Vector3(0,1,0)).project(original);
      emit('bowRelease',{x:x-width*anchor.x+(tip.x+1)*width/2,y:y-height*anchor.y+(1-tip.y)*height/2});
    });
    if(options.entity)arrowImpactViews.set(options.entity,{frame,options:{...options},view:{matrix:[...view.matrix]}});
    const groundOptions=options.stream?.drop?{...options,y:options.y-options.stream.drop}:options;
    const snowSurface=options.entity&&options.outdoor!==false?gpu.unitSnowSurface:null;
    if(snowSurface||gpu.unitWaterSurface?.active||options.stream?.water>0||asset.workshopPoseKey==='settled')unitSnowGroundMatrix(original,groundOptions,view,snowGroundMatrix);
    if(asset.workshopPoseKey==='settled'&&options.outdoor!==false)pressCorpseIntoSnow(asset.group,options.entity,snowGroundMatrix);
    if(asset.workshopPoseKey==='settled'&&options.outdoor!==false&&gpu.corpseWaterSample){
      if(cacheCorpseWaterline(asset.group,options.entity,snowGroundMatrix,factor,options.stream?.depth||0,gpu.corpseWaterSample,{terrain:gpu.unitWaterSurface?.revision,level:gpu.unitWaterSurface?.level}))options.requestMotionFrame?.();
    }else if(standingWaterlineEligible(options.entity)&&options.walkSeconds===undefined&&options.outdoor!==false&&gpu.corpseWaterSample&&(gpu.unitWaterSurface?.active||options.stream?.water>0)){
      if(cacheStandingWaterline(asset.group,options.entity,snowGroundMatrix,factor,options.stream?.depth||0,gpu.corpseWaterSample,{terrain:gpu.unitWaterSurface?.revision,level:gpu.unitWaterSurface?.level},asset.workshopPoseKey||frame.yaw))options.requestMotionFrame?.();
    }else if(clearUnitWaterline(options.entity)){
      options.requestMotionFrame?.();
    }
    const snowTint=asset.corpseSnow?.value>0?corpseSnowTint(asset.corpseSnow.value):null;
    const snowLight=asset.corpseSnow?.value>0?snowAmbientDisplay((options.snowGroundLight||[0,0,0]).map((v,i)=>v*snowTint[i])):null;
    visitCombatMaterials(asset.group,m=>{
      bindLightingProfile(m,profile);
      bindUnitSnowOcclusion(m,snowSurface,snowGroundMatrix,factor,!!options.entity&&options.outdoor!==false,options.stream?.water||0,gpu.unitWaterSurface,options.stream?.depth||0,options.entity?.alive===false ? 1*(renderer.getRenderTarget()?.width||view.crop?.width||view.width)/(view.crop?.width||view.width):0);
      if(m.userData.corpseSnowMetres)m.userData.corpseSnowMetres.value=factor;
      if(snowLight&&m.userData.corpseSnowGroundDisplay)m.userData.corpseSnowGroundDisplay.value.copy(snowLight);
      m.color.copy(m.userData.baseColor);if(options.entity?.fireDeath&&!options.entity.alive)m.color.multiplyScalar(.045);m.userData.saturation.value=options.entity?.fireDeath&&!options.entity.alive?0:saturation;
      m.opacity=m.userData.baseOpacity*opacity;const transparent=!!m.userData.corpseSnowShell||m.opacity<1||m.userData.baseOpacity<1;if(m.transparent!==transparent){m.transparent=transparent;m.needsUpdate=true;}
    },{unique:asset.deduplicateMaterialBindings&&globalThis.adventurePartyDeduplicateMaterialBindings!==false});
    scene.add(asset.group);try{
      warmBowMaterials(renderer,scene,camera,asset.group);
      const target=renderer.getRenderTarget();if(target){target.userData??={};target.userData.corpseDisplaySpace=!!asset.corpseSnowPrepared;}
      if(!renderGiantDust(renderer,scene,camera,asset,options.entity,now,factor,ambient,sun))renderCorpseSnowLayers(renderer,scene,camera,asset.group,asset.corpseSnow?.value||0);
    }finally{scene.remove(asset.group);}
    gpu.reportUnitTriangles?.(asset.triangles);
    return true;

}
// Zero means uncapped: sample the elapsed-time pose on every display frame.
export const MODEL_ANIMATION_FPS=0;
export const modelPoseSeconds=seconds=>seconds;
// A settled corpse owns a baked pose, never resampling the shared live rig.
const settledCorpses=new WeakMap();
export function corpseSnowAmount(entity){const cached=settledCorpses.get(entity);return entity&&!entity.alive&&cached&&Number.isFinite(entity.deathPresentationStartedAt)&&cached.started===entity.deathPresentationStartedAt?cached.asset.corpseSnow?.value||0:0;}
export function settledCorpseImage(frame,options){
 const e=options.entity,c=settledCorpses.get(e);
 if(giantDustAge(e,performance.now())!==null)return null;
 if(options.stream?.settling)return null;
 if(!e||e.alive||!c||c.source!==frame.asset||c.started!==e.deathPresentationStartedAt)return null;
 const {x,y,width,height,anchor,rotation,solar,ambientPercent,outdoor,localLights,opacity=1,saturation=1,snowGroundLight}=options;
 return {owner:c.asset,outlineColor:corpseSnowOutline(c.asset.corpseSnow?.value||0,snowGroundLight||[0,0,0]),key:JSON.stringify([frame.yaw,globalThis.adventurePartyUnitViewYawOffset?.()||0,e.aimYawOffset||0,e.deathRotationDelta||0,e.corpseGroundPlane,
  x,y,width,height,anchor,rotation,solar,ambientPercent,outdoor,localLights,opacity,saturation,options.pixelsPerMetre,!!e.fireDeath,c.asset.corpseSnow?.value||0,snowGroundLight,options.snowSurfaceRevision,options.waterSurfaceRevision,options.stream?.wetShade,options.lightingProfile,usesDirectionalUnitSun(e),globalThis.adventurePartyShieldSpecularTest])};
}
// Share animation sampling across body, shadow and occluded outline passes.
export function sampleDirectPose(frame,entity,walkSeconds=entity?.walkPresentation?.seconds,now=performance.now(),width){
 let asset=frame.asset,animating=false;
 if(!asset.workshopSample)asset.rangedAimController?.restore();
 const corpse=entity&&!entity.alive&&Number.isFinite(entity.deathPresentationStartedAt);
 const cached=corpse&&settledCorpses.get(entity);
 const frozen=cached&&cached.source===frame.asset&&cached.started===entity.deathPresentationStartedAt;
 if(frozen){asset=cached.asset;perf.count('settledCorpseCacheHits');}
 else
 if(asset.workshopSample){animating=perf.measure('workshopPoseSampling',()=>asset.workshopSample(entity,walkSeconds,now,arrowScaleForFrame(asset.camera,width)));}
 else if(entity&&!entity.alive&&Number.isFinite(entity.deathPresentationStartedAt)&&asset.deathActions){
  asset=asset.deathActions;const time=entity.deathPresentationStartedAt+modelPoseSeconds(Math.max(0,now-entity.deathPresentationStartedAt)/1000)*1000;const prior=asset.lastPose;
  if(prior?.entity===entity&&prior.time===time)animating=prior.animating;else{animating=perf.measure('poseSampling',()=>asset.sample(entity,time));asset.lastPose={entity,time,animating};perf.count('poseSamples');}
 }else if(walkSeconds!==undefined&&asset.walk){asset=asset.walk;const time=modelPoseSeconds(walkSeconds);if(asset.lastPose?.time!==time){perf.measure('poseSampling',()=>asset.sample(time));asset.lastPose={time};perf.count('poseSamples');}animating=true;}
 if(!asset.workshopSample&&entity?.rangedAim){
  asset.rangedAimController??=createRangedAim(THREE,asset.group);
  asset.rangedAimController.restore();
  asset.rangedAimController.apply(entity,now,/crossbow/i.test(entity.missileCatalogId||'')?'direct-fire':/sling/i.test(entity.missileCatalogId||'')?'sling':'bow');
  animating=animating||rangedAimWeight(entity,now)>0;
 }
 const deathProgress=entity&&!entity.alive ? (globalThis.adventurePartyCorpseProgress?.(entity,now)||0) : 0;
 if(!frozen)embeddedArrows.sync(asset.group,entity);
 if(corpse&&!frozen&&!animating&&deathProgress>=1){
  const source=asset;
  asset=perf.measure('corpseBake',()=>captureDirectUnit(source.group,source.camera,{shareTextures:true}));
  asset.workshopPoseKey='settled';
  asset.corpseSnow=registerCorpseSnow(entity);
  settledCorpses.set(entity,{source:frame.asset,started:entity.deathPresentationStartedAt,asset});
  perf.count('corpseBakes');
 }
 const viewOffset=globalThis.adventurePartyUnitViewYawOffset?.()||0;
 const yaw=frame.yaw+viewOffset+(entity?.walkPresentation?.yawOffset??entity?.aimYawOffset??0)+(entity?.deathRotationDelta||0)*deathProgress;
 asset.group.rotation.set(0,yaw,0);
 if(corpse&&deathProgress>0&&globalThis.adventurePartyCorpseSlope&&width){
  const camera=asset.camera;camera.updateMatrixWorld(true);const m=camera.matrixWorldInverse.elements,scale=width/(camera.right-camera.left),up=Math.sqrt(Math.max(.0001,1-camera.matrixWorld.elements[6]**2));
  const sx=-globalThis.adventurePartyCorpseSlope(entity,scale*m[0],-scale*m[1])/(scale*up);
  const sz=-globalThis.adventurePartyCorpseSlope(entity,scale*m[8],-scale*m[9])/(scale*up);
  const normal=new THREE.Vector3(-sx,1,-sz).normalize(),tilt=new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0,1,0),normal);
  const eased=new THREE.Quaternion().slerp(tilt,deathProgress);
  asset.group.quaternion.premultiply(eased);
 }
 asset.group.updateMatrixWorld(true);
 asset.captureBoulder?.(entity);
 return {asset,yaw,animating:animating||(deathProgress>0&&deathProgress<1),live:!!asset.workshopSample||asset!==frame.asset};
}
let maskRenderer;
// The selected backend supplies this renderer before the synchronous mask path.
export function installLiveOutlineRenderer(renderer){
 const previous=maskRenderer;maskRenderer=renderer;previous?.dispose();
 return ()=>{if(maskRenderer===renderer)maskRenderer=undefined;renderer.dispose();};
}
const maskScene=new THREE.Scene(),maskMaterial=new THREE.MeshBasicMaterial({color:0xffffff,side:THREE.DoubleSide});
const liveShadowCache=new WeakMap();
// Standing instances share immutable bone/transform snapshots, not actor state.
const sharedStandingShadows=new WeakMap();
function liveShadow(image,entity,width){
 const frame=frames.get(image);if(!frame)return null;
 // Prepared standing poses must use the same geometry/camera as the body too.
 // Older saved 2D shadow captures can have a different pose or scale.
 if(framePoseEligible(frame,entity))return useFramePose(frame,entity,width,undefined,pose=>shadowForPose(frame,entity,width,pose));
 const pose=sampleDirectPose(frame,entity,undefined,undefined,width);
 if(globalThis.adventurePartyReusePreparedPoses!==false&&perf.frame>0&&pose.animating&&entity?.alive&&pose.asset.preparedPoseSafe&&!embeddedArrows.revision(entity))preparedPoses.save(entity,frame,width,perf.frame,pose);
 return shadowForPose(frame,entity,width,pose);
}
function shadowForPose(frame,entity,width,pose){
 const time=entity?.walkPresentation?modelPoseSeconds(entity.walkPresentation.seconds):(pose.animating?modelPoseSeconds(Math.max(0,performance.now()-entity.deathPresentationStartedAt)/1000):'held');
 const key=[pose.yaw,...pose.asset.group.quaternion.toArray(),pose.asset.workshopPoseKey??time,entity?.deathPresentationStartedAt,embeddedArrows.revision(entity)].join(':');
 const cached=entity&&liveShadowCache.get(entity);if(cached?.key===key&&cached.asset===pose.asset)return cached.geometry;
 const share=!embeddedArrows.revision(entity)&&entity?.alive&&!pose.animating&&!entity.treeHauler&&!entity.treeInteraction&&!entity.carriedTreeLog&&!entity.carriedBoulder;
 let shared=share?sharedStandingShadows.get(pose.asset):null;
 const sharedKey=share?[key,...pose.asset.camera.projectionMatrix.elements,...pose.asset.camera.matrixWorldInverse.elements].join(':'):null;
 let geometry=shared?.get(sharedKey);
 if(geometry){shared.delete(sharedKey);shared.set(sharedKey,geometry);perf.count('sharedStandingShadowHits');}
 else{
  geometry=perf.measure('shadowSnapshot',()=>snapshotGpuCaster(pose.asset.group,pose.asset.camera,{transformsReady:!pose.asset.captureBoulder&&globalThis.adventurePartyReuseShadowTransforms!==false}));
  if(share){if(!shared){shared=new Map();sharedStandingShadows.set(pose.asset,shared);}shared.set(sharedKey,geometry);if(shared.size>24)shared.delete(shared.keys().next().value);}
 }
 if(entity)liveShadowCache.set(entity,{key,asset:pose.asset,geometry});
 return geometry;
}
function liveOutline(image,entity,width,height){
 const frame=frames.get(image);if(!frame)return null;
 if(framePoseEligible(frame,entity))return useFramePose(frame,entity,width,undefined,pose=>renderLiveOutlinePose(pose,width,height));
 return renderLiveOutlinePose(sampleDirectPose(frame,entity,undefined,undefined,width),width,height);
}
function renderLiveOutlinePose(pose,width,height){
 if(!pose.live)return null;
 maskRenderer ||= new THREE.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer:true});
 maskRenderer.setPixelRatio(1);maskRenderer.setSize(Math.max(1,Math.ceil(width)),Math.max(1,Math.ceil(height)),false);
 maskRenderer.setClearColor(0,0);maskScene.overrideMaterial=maskMaterial;maskScene.add(pose.asset.group);
 try{maskRenderer.render(maskScene,pose.asset.camera);}finally{maskScene.remove(pose.asset.group);}
 maskRenderer.domElement._liveUnitMask=true;
 return maskRenderer.domElement;
}
function gpuOutline(gpu,image,entity,options){
 const frame=frames.get(image);if(!frame||!gpu?.unitOutline)return false;
 const {pad,width,height}=options;
 if(framePoseEligible(frame,entity)){
  // Release the borrowed rig before unitOutline flushes pending body commands.
  const shapeCache=useFramePose(frame,entity,width,undefined,pose=>{
   const camera=pose.asset.camera;camera.updateMatrixWorld(true);
   return pose.animating?null:{owner:pose.asset,key:[pose.asset.workshopPoseKey||'held',pose.yaw,...pose.asset.group.quaternion.toArray(),width,height,pad,...camera.projectionMatrix.elements,...camera.matrixWorld.elements].join(':')};
  });
  return gpu.unitOutline(renderer=>useFramePose(frame,entity,width,undefined,pose=>renderOutlinePose(renderer,pose,width,height,pad)),{...options,shapeCache});
 }
 // Borrow inside the callback, after unitOutline flushes queued body draws.
 if(globalThis.adventurePartyReusePreparedPoses!==false&&globalThis.adventurePartyReuseOutlinePoses!==false&&frame.asset.preparedPoseSafe&&!embeddedArrows.revision(entity)){
  const available=preparedPoses.has(entity,frame,width,perf.frame);
  if(available)return gpu.unitOutline(renderer=>preparedPoses.use(entity,frame,width,perf.frame,prepared=>{
   const pose=prepared||sampleDirectPose(frame,entity,undefined,undefined,width);
   if(prepared)perf.count('preparedOutlinePoseReuses');
   renderOutlinePose(renderer,pose,width,height,pad);
  }),{...options,shapeCache:null});
 }
 const pose=sampleDirectPose(frame,entity,undefined,undefined,width),original=pose.asset.camera;
 original.updateMatrixWorld(true);
 const shapeCache=pose.animating?null:{owner:pose.asset,key:[pose.asset.workshopPoseKey||'held',embeddedArrows.revision(entity),pose.yaw,...pose.asset.group.quaternion.toArray(),width,height,pad,...original.projectionMatrix.elements,...original.matrixWorld.elements].join(':')};
 return gpu.unitOutline(renderer=>renderOutlinePose(renderer,pose,width,height,pad),{...options,shapeCache});
}
function renderOutlinePose(renderer,pose,width,height,pad){
 const original=pose.asset.camera;original.updateMatrixWorld(true);
 const camera=original.clone(),dx=(camera.right-camera.left)/width*pad,dy=(camera.top-camera.bottom)/height*pad;
 camera.left-=dx;camera.right+=dx;camera.top+=dy;camera.bottom-=dy;camera.updateProjectionMatrix();
 maskScene.overrideMaterial=maskMaterial;maskScene.add(pose.asset.group);
 try{if(!(globalThis.adventurePartyOutlineAttachmentPilot!==false&&pose.asset.outlineAttachmentPilot&&renderer.combatOutlineAttachments?.draw(renderer,maskScene,camera,pose.asset.group,maskMaterial,{transformsReady:true})))renderer.render(maskScene,camera);}finally{maskScene.remove(pose.asset.group);}
}

globalThis.adventurePartyDirectUnits={memorySnapshot:snapshotLiveAppearanceMemory,prepareArrowImpact:(entity,impact)=>embedArrow(entity,impact,true),embedArrow,clearEmbeddedArrows:entity=>{embeddedArrows.clear(entity);arrowImpactViews.delete(entity);},draw,gpuOutline,liveShadow,liveOutline,corpseSnowAmount,corpseGroundPoint,corpseGroundBlend,enabled:()=>true};
