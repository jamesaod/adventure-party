import {populateReactionDefaults} from './native-reaction-defaults.mjs';
import {setWeaponCatalog,prepareSetEquipment} from './native-workshop-set-equipment.mjs';
import {createHandPose} from '../js/mob-workshop-hand-pose.mjs';
import {baselineFit,applyHandCalibration,captureHandCalibration,THREE as FitTHREE} from './native-workshop-fits.mjs';
// File-based requests keep the native UI responsive and reuse original authoring logic.
import fs from 'node:fs/promises';import path from 'node:path';import {fileURLToPath} from 'node:url';import {createHash,randomUUID} from 'node:crypto';
import {openNativeProject,saveNativeProject,importNativeRepository,compileNativeProject,exportNativeArchive,nativeWorkshopIssues,nativeWorkshopLimitations} from './native-workshop-project.mjs';
import {readWorkshopArchive} from './publish-workshop-unit.mjs';
import {MODULES,WORKSHOP_CLASSES,ACTION_SLOTS,readiness,assignClip,newDraft,validateDraft} from '../js/mob-workshop-core.mjs';
import {saveFit,savedFit,fitKey,resetFit} from '../js/mob-workshop-fit-store.mjs';
import {STUDIO_WEAPONS,STUDIO_OFF_HAND_WEAPONS,normalizeEquipment,normalizeOffHandEquipment} from '../js/studio-equipment.mjs';import {STUDIO_SHIELDS,normalizeShield} from '../js/studio-shield.mjs';import {BACK_ITEMS,normalizeBackEquipment} from '../js/studio-back-equipment.mjs';
import {ITEM_CATALOG} from '../js/item-catalog.mjs';
import {RACE_PROFILES,GENDERS} from '../js/racial-traits.mjs';
import {MOB_SPELLS} from '../js/mob-class-rules.mjs';
import {creatureIssues,equipmentSummary,instantiateCreature} from '../js/mob-workshop-creature.mjs';
import {sampleWeaponLoadout} from '../js/workshop-weapon-loadouts.mjs';
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const sha=b=>createHash('sha256').update(b).digest('hex');
function lite(project){const pack=structuredClone(project.pack);validateDraft(pack.draft);pack.draft.clips=pack.draft.clips.map(c=>{const {data,...info}=c;return info;});return {pack,revision:project.revision,review:readiness(structuredClone(project.pack.draft)),limitations:nativeWorkshopLimitations(project.pack.draft),issues:nativeWorkshopIssues(project.pack.draft),published:!!project.published,fits:Object.fromEntries(['main','off','shield','back'].map(slot=>[slot,savedFit(structuredClone(project.pack.draft),slot)]))};}
async function exists(file){try{await fs.access(file);return true;}catch{return false;}}
async function current(r){
 const saved=await openNativeProject(r.library,r.id);
 if(!r.published)return saved;
 const pack=JSON.parse(await fs.readFile(path.join(repo,'data/mobs',r.id+'.workshop-unit.json'),'utf8'));
 const file=path.resolve(repo,pack.model.file);if(!file.startsWith(repo+path.sep))throw Error('Published model path escapes repository');
 const bytes=await fs.readFile(file);if(sha(bytes)!==pack.model.sha256)throw Error('Published model checksum mismatch');
 return {...saved,pack,bytes,published:true};
}
function editedPack(p,r){
 if(p.revision!==r.revision)throw Error('Draft changed; reopen before saving');
 const pack=structuredClone(p.pack),draft=structuredClone(r.draft);
 const original=new Map(p.pack.draft.clips.map(c=>[c.id,c]));
 draft.clips=draft.clips.map(c=>{if(!original.has(c.id))throw Error('Import animation before referencing it');return {...original.get(c.id),...c,data:original.get(c.id).data};});
 // UI edits per-slot fits; shared original function also maintains per-item storage.
 for(const [slot,fit] of Object.entries(r.fits||{}))if(fit)saveFit(draft,slot,fit);
 pack.draft=draft;pack.name=draft.name;return pack;
}
async function save(r){
 const p=await current(r),pack=editedPack(p,r);
 await populateReactionDefaults({repo,bytes:p.bytes,draft:pack.draft});
 await saveNativeProject(r.library,r.id,pack,p.bytes,{expectedRevision:r.revision});return openNativeProject(r.library,r.id);
}
export async function request(r){
 if(!r.library||!path.isAbsolute(r.library))throw Error('Absolute native library path required');
 if(r.op==='set-equipment'){const p=await current(r),pack=editedPack(p,r);return prepareSetEquipment({repo,directory:p.directory,bytes:p.bytes,draft:pack.draft,selection:r.selection,setId:r.setId,previewAssignment:r.previewAssignment});}
 if(r.op==='hand-deltas'){
  const root=new FitTHREE.Group(),bones=r.bones.map(b=>{const n=new FitTHREE.Bone();n.name=b.name;if(b.position)n.position.fromArray(b.position);if(b.rotation)n.quaternion.fromArray(b.rotation);if(b.scale)n.scale.fromArray(b.scale);return n;});
  r.bones.forEach((b,i)=>(b.parent<0?root:bones[b.parent]).add(bones[i]));root.updateMatrixWorld(true);
  const hand=createHandPose(FitTHREE);hand.bind(root);hand.apply(r.before);const before=bones.map(b=>b.quaternion.clone());hand.restore();hand.apply(r.after);
  const result=bones.map((b,i)=>({index:i,q:before[i].normalize().invert().multiply(b.quaternion.clone().normalize()).normalize().toArray()})).filter(b=>Math.abs(b.q[3])<1-1e-12);hand.restore();return result;
 }
 if(r.op==='quiver-calibrate'){const p=await current(r),pack=editedPack(p,r);const {calibrateWorkshopQuiver}=await import('./native-workshop-quiver.mjs');return calibrateWorkshopQuiver({repo,draft:pack.draft,bytes:p.bytes,out:path.join(p.directory,'quiver-work',randomUUID()),assignment:r.assignment,preview:!!r.preview});}
 if(r.op==='flail-lab-settings'){
  const {normalizeFlailTuning}=await import('../js/flail-tuning.mjs');
  return {tuning:normalizeFlailTuning(JSON.parse(await fs.readFile(path.join(r.library,'flail-lab-tuning.json'),'utf8')))};
 }
 if(r.op==='open-tool'){
  if(!['character-creator.html','synty-workshop.html','flail-test.html'].includes(r.page))throw Error('Unknown Workshop tool');
  if(!await exists(path.join(repo,r.page)))throw Error('Original creator files are not installed in this package');
  const stateFile=path.join(r.library,'browser-tools.json');let state;
  try{state=JSON.parse(await fs.readFile(stateFile,'utf8'));const health=await fetch(state.url+'/__workshop_health',{signal:AbortSignal.timeout(1000)}).then(r=>r.json());if(health.token!==state.token||health.root!==repo)state=null;}catch{state=null;}
  if(!state){
   await fs.mkdir(r.library,{recursive:true});await fs.unlink(stateFile).catch(()=>{});
   const {spawn}=await import('node:child_process');
   const child=spawn(process.execPath,[path.join(repo,'scripts/native-workshop-tools-server.mjs'),repo,stateFile],{detached:true,stdio:'ignore',windowsHide:true});child.unref();
   for(let i=0;i<100;i++){await new Promise(resolve=>setTimeout(resolve,50));try{state=JSON.parse(await fs.readFile(stateFile,'utf8'));break;}catch{}}
   if(!state)throw Error('Original tool server did not start');
  }
  if(r.page==='flail-test.html'){const {normalizeFlailTuning}=await import('../js/flail-tuning.mjs');await fs.writeFile(path.join(r.library,'flail-lab-tuning.json'),JSON.stringify(normalizeFlailTuning(r.tuning)));}
  return {url:state.url+'/'+r.page};
 }
 if(r.op==='flail-status' ||r.op==='flail-bake'){
  const p=await current(r),pack=editedPack(p,r),draft=pack.draft;
  const {assignedFlailRows}=await import('../js/workshop-animation-context.mjs');
  const {resolveAssignment}=await import('../js/mob-workshop-core.mjs');
  const {flailSignature}=await import('../js/flail-bake-signature.mjs');
  const {normalizeFlailTuning}=await import('../js/flail-tuning.mjs');
  if(r.op==='flail-bake'){
   const {bakeWorkshopFlail}=await import('./native-workshop-flail.mjs');
   draft.flailPhysics=await bakeWorkshopFlail({repo,draft,bytes:p.bytes,out:path.join(p.directory,'flail-work',randomUUID())});
  }
  const tuning=normalizeFlailTuning(draft.flailPhysics?.tuning),rows=[];
  for(const row of assignedFlailRows(draft,resolveAssignment)){
   const record=draft.flailPhysics?.bakes?.[row.id],signature=await flailSignature(draft,row,tuning,draft.equipment.grips.main);
   rows.push({id:row.id,slot:row.slot,source:row.source,clipId:row.clip.id,name:row.clip.name,assignment:row.assignment,state:record?.signature===signature?'Baked · review':record?'Needs rebake':'Not baked'});
  }
  return {rows,tuning,...(r.op==='flail-bake'?{physics:draft.flailPhysics}:{})};
 }
 if(r.op==='back-default')return {fit:normalizeBackEquipment({item:'auto'})};
 if(r.op==='reference-prop'){
  const p=await current(r),pack=editedPack(p,r);const {referenceProp}=await import('./native-workshop-reference-prop.mjs');
  return referenceProp({repo,bytes:p.bytes,draft:pack.draft,slot:r.slot});
 }
 if(r.op==='reference-fit'){
  const p=await current(r),pack=editedPack(p,r);
  return {fit:await baselineFit(pack.draft,p.bytes,r.slot,true)};
 }
 if(r.op==='animation-catalog'){
  const {animationCatalog}=await import('./native-workshop-animation-library.mjs');return animationCatalog(repo);
 }
 if(r.op==='library-animation'){
  const p=await current(r),pack=editedPack(p,r);
  const {importLibraryAnimations}=await import('./native-workshop-animation-library.mjs');
  const imported=await importLibraryAnimations({repo,bytes:p.bytes,draft:pack.draft,source:r.source,keys:r.keys});
  pack.draft.clips=imported.clips;
  const archive=path.join(p.directory,'animation-sources');await fs.mkdir(archive,{recursive:true});
  for(const src of imported.sources)await fs.writeFile(path.join(archive,sha(src.bytes)+path.extname(src.file)),src.bytes);
  await saveNativeProject(r.library,r.id,pack,p.bytes,{expectedRevision:r.revision});
  const selectedClipId=imported.ids.at(-1);
  let previewClip=null,previewFallback=null;
  if(r.incrementalPreview)try{previewClip=await (await import('./native-workshop-animation-library.mjs')).prepareNativePreviewClip({bytes:p.bytes,draft:pack.draft,id:selectedClipId,handPose:r.previewHandPose});}catch(error){previewFallback=error.message;}
  // An unsupported incremental binding must not lose the newly saved revision.

  return {...lite(await openNativeProject(r.library,r.id)),selectedClipId,importedIds:imported.ids,previewClip,previewFallback};
 }
 if(r.op==='list'){
  const entries=new Map();
  for(const file of await fs.readdir(path.join(repo,'data/mobs'))){if(!file.endsWith('.workshop-unit.json'))continue;const p=JSON.parse(await fs.readFile(path.join(repo,'data/mobs',file)));entries.set(p.id,{id:p.id,name:p.name,saved:false});}
  await fs.mkdir(r.library,{recursive:true});
  for(const id of await fs.readdir(r.library)){if(!/^[a-z0-9][a-z0-9-]{1,79}$/.test(id)||!await exists(path.join(r.library,id,'head.json')))continue;try{const p=await openNativeProject(r.library,id);entries.set(id,{id,name:p.pack.name,saved:true});}catch(error){entries.set(id,{id,name:id+' (needs repair)',error:error.message,saved:true});}}
  const modelCatalog=JSON.parse(await fs.readFile(path.join(repo,'data/studio-models.json'),'utf8'));
  return {weaponLibrary:setWeaponCatalog(),modules:MODULES,classes:WORKSHOP_CLASSES,races:RACE_PROFILES,genders:GENDERS,spells:MOB_SPELLS.map(({id,name,level,spellGroup})=>({id,name,level,spellGroup})),models:modelCatalog.models.filter(m=>!modelCatalog.studioModelIds||modelCatalog.studioModelIds.includes(m.id)).map(m=>({...m,sourcePath:path.join(repo,m.file)})),entries:[...entries.values()],slots:ACTION_SLOTS,offWeapons:STUDIO_OFF_HAND_WEAPONS.map(({id,label})=>({id,label})),weapons:STUDIO_WEAPONS.map(({id,label})=>({id,label})),shields:STUDIO_SHIELDS.map(({id,label})=>({id,label})),back:BACK_ITEMS.map(({id,label})=>({id,label})),items:Object.values(ITEM_CATALOG).map(({id,name,category,rules})=>({id,name,category,handsRequired:rules?.handsRequired||1}))};
 }
 if(r.op==='inspect'){
  const d=structuredClone(r.draft);validateDraft(d);
  return {review:readiness(d),equipment:equipmentSummary(d),creature:creatureIssues(d),limitations:nativeWorkshopLimitations(d),issues:nativeWorkshopIssues(d),sample:r.sample==='creature'?instantiateCreature(d,{id:'workshop-sample'}):r.sample==='loadout'?sampleWeaponLoadout(d):null};
 }
 if(r.op==='repository-model'){
  const c=JSON.parse(await fs.readFile(path.join(repo,'data/studio-models.json'),'utf8')),m=c.models.find(x=>x.id===r.modelId&&(!c.studioModelIds||c.studioModelIds.includes(x.id)));
  if(!m)throw Error('Unknown library model');
  return request({...r,op:'model',file:path.join(repo,m.file)});
 }
 if(r.op==='open'){
  if(!await exists(path.join(r.library,r.id,'head.json')))await importNativeRepository({repo,library:r.library,id:r.id});
  let p=await current(r);
  if(!r.published&&await populateReactionDefaults({repo,bytes:p.bytes,draft:p.pack.draft})){await saveNativeProject(r.library,r.id,p.pack,p.bytes,{expectedRevision:p.revision});p=await current(r);}
  return lite(p);
 }
 if(r.op==='bow-sequence'){
  const p=await save(r),pack=structuredClone(p.pack),d=pack.draft,recipe=structuredClone(r.recipe);
  const sources=['notch','shoot'].map(key=>d.clips.find(c=>c.id===recipe[key].clipId));
  if(sources.some(c=>!c))throw Error('Select both bow clips');
  const THREE=await import('../assets/vendor/three/three.module.min.js');
  const {buildBowSequence}=await import('../js/bow-animation-sequence.mjs');
  const result=buildBowSequence(...sources.map(c=>THREE.AnimationClip.parse(c.data)),recipe);
  const assigned=new Set(Object.values(d.assignments).flat().map(a=>a.clipId));
  let clip=d.clips.find(c=>c.bowSequencePreview&&!assigned.has(c.id));
  if(!clip){clip={id:randomUUID()};d.clips.push(clip);}
  Object.assign(clip,{name:result.clip.name,duration:result.clip.duration,data:THREE.AnimationClip.toJSON(result.clip),bowSequence:recipe,bowSequencePreview:!r.apply});
  const assignment={clipId:clip.id,start:0,end:clip.duration,speed:1,loop:false,bowTiming:result.bowTiming};
  if(r.apply)assignClip(d,'bow',assignment);
  await saveNativeProject(r.library,r.id,pack,p.bytes,{expectedRevision:p.revision});
  return {...lite(await openNativeProject(r.library,r.id)),selectedClipId:clip.id,previewAssignment:assignment};
 }
 if(r.op==='equipment'){
  if(!['main','off','shield','back'].includes(r.slot))throw Error('Unknown slot');
  const p=await save(r),pack=structuredClone(p.pack),d=pack.draft;d.equipment[r.slot]=r.item;
  let fit=savedFit(d,r.slot);
  if(!fit&&r.item!=='none')fit=r.slot==='shield'?normalizeShield({leftHandShield:r.item}):r.slot==='back'?normalizeBackEquipment({item:r.item}):applyHandCalibration(FitTHREE,await baselineFit(d,p.bytes,r.slot),d.equipment.handCalibrations?.[r.slot]);
  if(fit&&['main','off'].includes(r.slot))fit=(r.slot==='off'?normalizeOffHandEquipment:normalizeEquipment)(fit);
  if(fit)saveFit(d,r.slot,fit);else delete d.equipment.grips[r.slot];
  await saveNativeProject(r.library,r.id,pack,p.bytes,{expectedRevision:p.revision});return lite(await openNativeProject(r.library,r.id));
 }
 if(r.op==='calibration'){
  if(!['main','off'].includes(r.slot))throw Error('Choose a hand slot');
  const p=await current(r);if(p.revision!==r.revision)throw Error('Draft changed; reopen before calibration');
  const pack=structuredClone(p.pack),d=pack.draft,base=await baselineFit(d,p.bytes,r.slot);
  d.equipment.handCalibrations??={};
  if(r.action==='capture'){
   const fitted=savedFit(d,r.slot);if(!fitted)throw Error('Fit this item first');
   d.equipment.handCalibrations[r.slot]=captureHandCalibration(FitTHREE,base,fitted);
  }else if(r.action==='reset'){
   delete d.equipment.handCalibrations[r.slot];resetFit(d,r.slot);saveFit(d,r.slot,base);
  }else throw Error('Unknown calibration action');
  await saveNativeProject(r.library,r.id,pack,p.bytes,{expectedRevision:p.revision});return lite(await openNativeProject(r.library,r.id));
 }
 if(r.op==='save')return lite(await save(r));
 if(r.op==='preview'||r.op==='activate'){
  const p=r.draft&&r.op==='activate'?await save(r):await current(r);
  const previewPack=r.draft&&r.op==='preview'?editedPack(p,r):null;
  const built=await compileNativeProject({repo,library:r.library,id:r.id,preview:r.op==='preview',previewPack,previewBytes:previewPack?p.bytes:null});
  if(r.op==='activate'){const file=path.join(p.directory,'active.json'),tmp=file+'.'+randomUUID()+'.tmp';await fs.writeFile(tmp,JSON.stringify(built));await fs.rename(tmp,file);}
  return {...lite(p),build:built};
 }
 if(r.op==='export'){if(r.draft)await save(r);return exportNativeArchive({library:r.library,id:r.id,file:r.file});}
 if(r.op==='import-info'){const archive=await readWorkshopArchive(r.file);const id=archive.draft.publishedSource?.id||archive.draft.name.toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,'').slice(0,60)+'-'+sha(archive.bytes).slice(0,8);return {id,name:archive.draft.name,exists:await exists(path.join(r.library,id,'head.json'))};}
 if(r.op==='import'){
  const archive=await readWorkshopArchive(r.file),id=r.id||archive.draft.publishedSource?.id;
  if(!id)throw Error('Enter a stable MOB ID for this archive');
  if(archive.draft.publishedSource?.id&&archive.draft.publishedSource.id!==id)throw Error('Use the archive stable ID, then Save copy if a new identity is wanted');
  let expected=null;if(await exists(path.join(r.library,id,'head.json'))){if(!r.replace)throw Error('ID exists: enable Replace saved project to import over it');expected=(await openNativeProject(r.library,id)).revision;}
  const pack={schema:'adventure-party.workshop-unit',version:1,id,name:archive.draft.name,draft:archive.draft,model:{file:`assets/workshop-units/${id}/${archive.hash}.${archive.extension}`,sha256:archive.hash},mob:{encounterEnabled:true,revision:1}};
  await populateReactionDefaults({repo,bytes:archive.bytes,draft:pack.draft});
  await saveNativeProject(r.library,id,pack,archive.bytes,{expectedRevision:expected,original:archive.source});return {...lite(await openNativeProject(r.library,id)),id};
 }
 if(r.op==='clone'){
  const p=await current(r),pack=structuredClone(p.pack);pack.id=r.newId;pack.name=r.name||pack.name+' copy';pack.draft.name=pack.name;delete pack.draft.publishedSource;
  await saveNativeProject(r.library,r.newId,pack,p.bytes,{original:Buffer.from(JSON.stringify(p.pack))});return {...lite(await openNativeProject(r.library,r.newId)),id:r.newId};
 }
 if(r.op==='model'){
  if(!/\.glb$/i.test(r.file))throw Error('Choose an embedded GLB 2 model');
  const bytes=await fs.readFile(r.file),hash=sha(bytes),id=r.id;
  const THREE=await import('../assets/vendor/three/three.module.min.js');
  const {registerHooks}=await import('node:module');registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
  const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
  const loaded=await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'');
  const {prepareStudioAnimations}=await import('../js/studio-animations.mjs');
  const d=newDraft();d.name=path.basename(r.sourceOriginal||r.file,path.extname(r.sourceOriginal||r.file));d.model={id:hash,file:path.basename(r.file),name:path.basename(r.file)};
  d.clips=prepareStudioAnimations(loaded.animations).map(c=>({id:randomUUID(),name:c.name,duration:c.duration,data:THREE.AnimationClip.toJSON(c)}));
  const draft=validateDraft(d),pack={schema:'adventure-party.workshop-unit',version:1,id,name:draft.name,draft,model:{file:'assets/workshop-units/'+id+'/'+hash+'.glb',sha256:hash},mob:{encounterEnabled:true,revision:1}};
  if(r.replaceCurrent){
   loaded.scene.updateMatrixWorld(true);
   const height=new THREE.Box3().setFromObject(loaded.scene,true).getSize(new THREE.Vector3()).y;
   if(!Number.isFinite(height)||height<=0)throw Error('The model has no visible geometry.');
   const previous=await save(r),replacement=structuredClone(previous.pack),target=replacement.draft;
   // Original installModel(..., restore=false) reset contract. Authored identity stays.
   target.model=d.model;target.modelUpAxis='Y';target.clips=d.clips;target.assignments={};delete target.reactionDefaultsVersion;
   await populateReactionDefaults({repo,bytes,draft:target});
   target.checks.ground=false;target.checks.equipment=false;target.equipment.grips={};target.equipment.fitsByItem={};target.equipment.fitStoreVersion=1;
   delete target.equipment.handCalibrations;delete target.equipment.primaryHandPose;
   replacement.model=pack.model;
   await saveNativeProject(r.library,id,replacement,bytes,{expectedRevision:previous.revision,original:bytes});
  }else {await populateReactionDefaults({repo,bytes,draft:pack.draft});await saveNativeProject(r.library,id,pack,bytes,{original:r.sourceOriginal?await fs.readFile(r.sourceOriginal):bytes});}
  return lite(await openNativeProject(r.library,r.id));
 }
 if(r.op==='animation'){
  const p=await current(r),pack=structuredClone(p.pack);const bytes=await fs.readFile(r.file);
  const THREE=await import('../assets/vendor/three/three.module.min.js');
  const {registerHooks}=await import('node:module');registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
  let clips,sourceScene;
  if(/\.fbx$/i.test(r.file)){const {FBXLoader}=await import('../assets/vendor/three/addons/loaders/FBXLoader.js');sourceScene=new FBXLoader().parse(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'');clips=sourceScene.animations;}
  else if(/\.glb$/i.test(r.file)){const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');const source=await new GLTFLoader().register(()=>({name:'native-headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'');sourceScene=source.scene;clips=source.animations;}
  else {const input=JSON.parse(bytes);clips=[THREE.AnimationClip.parse(input)];}
  if(sourceScene){
   const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
   const target=await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(p.bytes.buffer.slice(p.bytes.byteOffset,p.bytes.byteOffset+p.bytes.byteLength),'');
   const {prepareStudioAnimations}=await import('../js/studio-animations.mjs');const {retargetHumanoidClip}=await import('../js/mixamo-retarget.mjs');
   clips=prepareStudioAnimations(clips).map(c=>retargetHumanoidClip(THREE,c,sourceScene,target.scene,c.name,{mode:'world-bind-delta',hipTranslation:'scaled-world-y'}));
  }
  if(!clips.length)throw Error('No animation clips found');
  for(const clip of clips)pack.draft.clips.push({id:randomUUID(),name:clip.name||path.basename(r.file),duration:clip.duration,data:THREE.AnimationClip.toJSON(clip)});
  await saveNativeProject(r.library,r.id,pack,p.bytes,{expectedRevision:r.revision});
  const archive=path.join(p.directory,'animation-sources');await fs.mkdir(archive,{recursive:true});await fs.writeFile(path.join(archive,sha(bytes)+path.extname(r.file)),bytes);
  return lite(await openNativeProject(r.library,r.id));
 }
 throw Error('Unknown Workshop request: '+r.op);
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const [input,output]=process.argv.slice(2);let result;
 try{result={ok:true,result:await request(JSON.parse(await fs.readFile(input,'utf8')))};}catch(error){result={ok:false,error:error.message};}
 const tmp=output+'.tmp';await fs.writeFile(tmp,JSON.stringify(result));await fs.rename(tmp,output);
}
