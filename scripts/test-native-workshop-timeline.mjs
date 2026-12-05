import fs from 'node:fs/promises';import path from 'node:path';import os from 'node:os';import assert from 'node:assert/strict';import {fileURLToPath} from 'node:url';
import {timelineLayout,timelineHandles,sourceToTimeline,playbackToTimeline,timelineToPlayback,editTimeline} from '../js/animation-timeline.mjs';
import {request} from './native-workshop-rpc.mjs';
import {openNativeProject} from './native-workshop-project.mjs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {buildBowSequence} from '../js/bow-animation-sequence.mjs';
import {filterAnimationClips,animationCategory,animationAttackType,animationSex,ANIMATION_CATEGORIES} from '../js/workshop-animation-browser.mjs';
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const models=[
 {segments:[{id:'clip',label:'Trimmed',duration:4,start:.5,end:3,speed:.5}],events:[{id:'draw',label:'String attaches',segmentId:'clip',value:.6,before:'release'},{id:'release',label:'Release',segmentId:'clip',value:2.8,after:'draw'}]},
 {segments:[{id:'notch',label:'Notch',duration:3,start:.2,end:2.6,speed:1.5,blendOut:.2},{id:'shoot',label:'Shoot',duration:2,start:.1,end:1.8,speed:.75,blendOut:0}],events:[{id:'draw',label:'Attach',segmentId:'notch',value:1,beforeBlend:true},{id:'release',label:'Release',segmentId:'shoot',value:.4}]},
 {segments:[{id:'clip',label:'Frozen',duration:2,start:.5,end:.5,speed:1}],events:[],frozen:true}
];
const fixtures=[];
for(const model of models){
 for(const time of [0,.2,1,10])fixtures.push({q:{op:'timeline',model,time},expected:{...timelineLayout(model),handles:timelineHandles(model).map(h=>({...h,position:sourceToTimeline(model,h.segmentId,h.value)})),cursor:playbackToTimeline(model,time)}});
 for(const value of [-1,0,.6,2,20])fixtures.push({q:{op:'seek',model,value},expected:timelineToPlayback(model,value)});
 for(const h of timelineHandles(model))for(const value of [-10,h.value+.123,100])fixtures.push({q:{op:'edit',model,id:h.id,value},expected:editTimeline(model,h.id,value)});
}
const browserClips=[{id:'a',name:'Bow Shoot',duration:2,sex:'M',tailoredLibrary:true},{id:'b',name:'Walk 10',duration:3,sourceLibrary:'shared'},{id:'c',name:'Walk 2',duration:1,sex:'F',sourceLibrary:'kevin'},{id:'d',name:'Death',duration:4}];
for(const source of ['','loaded','tailored','shared','kevin'])for(const sex of ['','F'])for(const query of ['','walk','no match']){
 const q={op:'browser-state',clips:browserClips,source,sex,query,category:'movement',sort:'duration'};
 const candidates=browserClips.map((c,index)=>({...c,index,sourceGroup:c.tailoredLibrary?'tailored':c.sourceLibrary||'loaded'})).filter(c=>(!source||source==='loaded'||c.sourceGroup===source)&&(!sex||animationSex(c)===sex));
 const counts=new Map();for(const c of candidates){const k=animationCategory(c);counts.set(k,(counts.get(k)||0)+1);}
 const category=counts.has(q.category)?q.category:'';
 const clips=filterAnimationClips(candidates,{category,query}).sort((a,b)=>source==='tailored'?a.name.localeCompare(b.name,undefined,{numeric:true}):a.duration-b.duration).map(c=>({id:c.id,index:c.index,name:c.name,duration:c.duration,category:animationCategory(c),attackType:animationAttackType(c),sex:animationSex(c)}));
 fixtures.push({q,expected:{clips,total:candidates.length,category,categories:[['',`All categories (${candidates.length})`],...ANIMATION_CATEGORIES.filter(([id])=>counts.has(id)).map(([id,label])=>[id,`${label} (${counts.get(id)})`])]}});
}
await fs.writeFile(path.join(repo,'native/godot/workshop-timeline-fixtures.json'),JSON.stringify(fixtures));
const library=await fs.mkdtemp(path.join(os.tmpdir(),'workshop-sequence-'));
let opened=await request({op:'open',library,id:'wood-elf-archer'});
const source=opened.pack.draft.clips.find(c=>c.duration>1&&!c.bowSequence);assert.ok(source);
const recipe={notch:{clipId:source.id,start:0,end:source.duration,speed:1},shoot:{clipId:source.id,start:0,end:source.duration,speed:1},blend:.08,draw:.25,release:.2};
const originalAssignments=structuredClone(opened.pack.draft.assignments);
let composed=await request({op:'bow-sequence',library,id:opened.pack.id,revision:opened.revision,draft:opened.pack.draft,fits:opened.fits,recipe,apply:false});
assert.deepEqual(composed.pack.draft.assignments,originalAssignments);
let stored=await openNativeProject(library,opened.pack.id);const clip=stored.pack.draft.clips.find(c=>c.id===composed.selectedClipId),sourceFull=stored.pack.draft.clips.find(c=>c.id===source.id);
const expected=buildBowSequence(THREE.AnimationClip.parse(sourceFull.data),THREE.AnimationClip.parse(sourceFull.data),recipe);
const expectedData=THREE.AnimationClip.toJSON(expected.clip);
// AnimationClip allocates a fresh UUID on each composition; compare all content.
const {uuid:actualUuid,...actualContent}=clip.data;
const {uuid:expectedUuid,...expectedContent}=expectedData;
assert.ok(actualUuid&&expectedUuid);
assert.deepEqual(actualContent,expectedContent);
composed=await request({op:'bow-sequence',library,id:opened.pack.id,revision:composed.revision,draft:composed.pack.draft,fits:composed.fits,recipe,apply:true});
const assignedId=composed.selectedClipId;
const assignedData=(await openNativeProject(library,opened.pack.id)).pack.draft.clips.find(c=>c.id===assignedId).data;
recipe.draw=.35;
const preview=await request({op:'bow-sequence',library,id:opened.pack.id,revision:composed.revision,draft:composed.pack.draft,fits:composed.fits,recipe,apply:false});
assert.notEqual(preview.selectedClipId,assignedId,'Preview must not overwrite an assigned clip');
stored=await openNativeProject(library,opened.pack.id);
assert.deepEqual(stored.pack.draft.clips.find(c=>c.id===assignedId).data,assignedData);
assert.equal(stored.pack.draft.assignments.bow[0].clipId,assignedId);
console.log(`PASS ${fixtures.length} source timeline fixtures; exact original bow tracks; preview/assignment isolation. Test library: ${library}`);
