import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {request} from './native-workshop-rpc.mjs';
import {openNativeProject} from './native-workshop-project.mjs';
const library=path.resolve('.local/root-model-test-'+Date.now());
const cat=await request({op:'list',library});
for(const id of ['orc-warrior','wood-elf-archer']){
 const opened=await request({op:'open',library,id});
 const old=await openNativeProject(library,id);
 const draft=structuredClone(opened.pack.draft);draft.name+=' Model QA';
 const source=cat.models.find(m=>m.id.includes(id==='orc-warrior'?'elf':'orc'))||cat.models[0];
 const result=await request({op:'repository-model',library,id,revision:opened.revision,draft,fits:opened.fits,modelId:source.id,replaceCurrent:true});
 assert.equal(result.pack.draft.name,draft.name);
 for(const key of ['raceId','gender','stats','inventoryItems','weaponLoadouts','classes','creature','step','moduleOrderVersion'])assert.deepEqual(result.pack.draft[key],draft[key],key);
 assert.deepEqual(result.pack.draft.assignments,{});assert.deepEqual(result.pack.draft.equipment.grips,{});
 assert.equal(result.pack.draft.checks.ground,false);
 assert.notEqual(result.pack.model.sha256,old.pack.model.sha256);
 const directory=path.join(library,id);
 assert.deepEqual(await fs.readFile(path.join(directory,'models',old.pack.model.sha256+'.bin')),old.bytes);
 const head=JSON.parse(await fs.readFile(path.join(directory,'head.json')));
 const previous=JSON.parse(await fs.readFile(path.join(directory,'revisions',head.previous+'.json')));
 assert.equal(previous.draft.name,draft.name);assert.equal(previous.model.sha256,old.pack.model.sha256);
 const before=head.revision;
 await assert.rejects(request({op:'model',library,id,revision:result.revision,draft:result.pack.draft,file:path.resolve('package.json'),replaceCurrent:true}));
 assert.equal((await openNativeProject(library,id)).revision,before);
 console.log('PASS model replacement preserves authored data and recovery:',id);
}
