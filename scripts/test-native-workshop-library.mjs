import fs from 'node:fs/promises';import os from 'node:os';import path from 'node:path';import assert from 'node:assert/strict';
import {request} from './native-workshop-rpc.mjs';import {openNativeProject} from './native-workshop-project.mjs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {retargetKevinClip} from '../js/kevin-animation-retarget.mjs';import {levelBowDraw} from '../js/level-bow-draw.mjs';
import {portableAnimation} from './native-workshop-animation-library.mjs';
const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
const parse=b=>new GLTFLoader().register(()=>({name:'test-material',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength),'');
const library=await fs.mkdtemp(path.join(os.tmpdir(),'workshop-libraries-'));
const catalog=await request({op:'animation-catalog',library});assert.deepEqual(catalog.errors,[]);assert.ok(catalog.kevin.length>0&&catalog.shared.length>0);
let p=await request({op:'open',library,id:'wood-elf-archer'});const original=structuredClone(p.pack.draft.assignments);
const cases=[['shared',catalog.shared.find(e=>e.actionProfiles)],['shared',catalog.shared.find(e=>e.restoreSkinBindPose)],['kevin',catalog.kevin.find(e=>!e.masked&&!e.referenceBowTiming)],['kevin',catalog.kevin.find(e=>e.masked)],['kevin',catalog.kevin.find(e=>e.referenceBowTiming)]];
for(const [source,e]of cases){
 const key=source==='kevin'?e.sourceKey:e.file;
 p.pack.draft.name='Library test preserves pending edits';
 p=await request({op:'library-animation',library,id:p.pack.id,revision:p.revision,draft:p.pack.draft,fits:p.fits,source,keys:[key,key]});
 assert.deepEqual(p.pack.draft.assignments,original);assert.equal(p.pack.draft.name,'Library test preserves pending edits');
 const stored=await openNativeProject(library,p.pack.id),clip=stored.pack.draft.clips.find(c=>c.id===p.selectedClipId);assert.ok(clip.data.tracks.length>0);
 for(const t of clip.data.tracks){assert.ok(!/^[0-9a-f]{8}-/i.test(t.name),'Portable named binding required');assert.ok(t.times.every(Number.isFinite)&&t.values.every(Number.isFinite));}
 if(source==='kevin'){
  assert.equal(clip.sourceKey,key);assert.equal(clip.masked,e.masked);assert.equal(clip.kevinRetargetVersion,e.retargetVersion||(e.referenceBowTiming?3:2));assert.deepEqual(clip.referenceBowTiming,e.referenceBowTiming);
  const target=await parse(stored.bytes),donor=await parse(await fs.readFile(path.resolve('.local/kevin-animations',e.file)));
  let expected=retargetKevinClip(THREE,donor.animations.find(c=>c.name===e.name),donor.scene,target.scene,{label:e.displayName||`Kevin ${e.pack} ${e.sex} · ${e.name}`,masked:e.masked});
  if(e.referenceBowTiming)expected=levelBowDraw(THREE,expected,target.scene,e.referenceBowTiming);
  const {uuid:expectedId,...expectedData}=portableAnimation(expected,target.scene),{uuid:actualId,...actualData}=clip.data;
  assert.deepEqual(actualData,expectedData,'Original browser retarget tracks must match exactly');
 }
 else if(e.actionProfiles)assert.deepEqual(clip.actionProfiles,e.actionProfiles);
 const before=p.pack.draft.clips.length,clipId=p.selectedClipId;
 p=await request({op:'library-animation',library,id:p.pack.id,revision:p.revision,draft:p.pack.draft,fits:p.fits,source,keys:[key]});assert.equal(p.pack.draft.clips.length,before);assert.equal(p.selectedClipId,clipId);
 console.log('PASS',source,e.name||e.label,clip.data.tracks.length,'tracks; duplicate reuse');
}
const revision=p.revision;
await assert.rejects(request({op:'library-animation',library,id:p.pack.id,revision,draft:p.pack.draft,fits:p.fits,source:'kevin',keys:['missing']}),/Unknown library motion/);
assert.equal((await openNativeProject(library,p.pack.id)).revision,revision);
await assert.rejects(request({op:'library-animation',library,id:p.pack.id,revision:'stale',draft:p.pack.draft,fits:p.fits,source:'shared',keys:[catalog.shared[0].file]}),/Draft changed/);
// Version upgrade retains stable IDs and any assignments referencing the old clip.
const old=p.pack.draft.clips.find(c=>c.sourceLibrary==='kevin');old.kevinRetargetVersion=0;
p.pack.draft.assignments['one-handed-swing']=[{clipId:old.id,start:0,end:old.duration,speed:1,loop:false,mode:'animation'}];
const preserved=structuredClone(p.pack.draft.assignments);
p=await request({op:'library-animation',library,id:p.pack.id,revision:p.revision,draft:p.pack.draft,fits:p.fits,source:'kevin',keys:[old.sourceKey]});
assert.equal(p.selectedClipId,old.id);assert.deepEqual(p.pack.draft.assignments,preserved);assert.ok(p.pack.draft.clips.find(c=>c.id===old.id).kevinRetargetVersion>0);
p.pack.draft.clips=[];p.pack.draft.assignments={};
p=await request({op:'library-animation',library,id:p.pack.id,revision:p.revision,draft:p.pack.draft,fits:p.fits,source:'shared',keys:catalog.shared.map(e=>e.file)});
for(const e of catalog.shared)assert.ok(p.pack.draft.clips.some(c=>c.name===e.label),'Missing shared motion '+e.label);
assert.deepEqual(p.pack.draft.assignments,{});
const batch=await openNativeProject(library,p.pack.id);
for(const c of batch.pack.draft.clips)for(const t of c.data.tracks)assert.ok(t.values.every(Number.isFinite));
console.log('PASS version upgrade and full shared-library batch');
console.log('PASS catalogs, failed-import atomicity, stale revision, assignment preservation. Library:',library);
