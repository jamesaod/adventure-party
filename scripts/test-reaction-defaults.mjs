import fs from 'node:fs';import path from 'node:path';import assert from 'node:assert/strict';
import {populateReactionDefaults} from './native-reaction-defaults.mjs';
import {REACTION_SLOTS} from '../js/reaction-animation-slots.mjs';
import {validateDraft} from '../js/mob-workshop-core.mjs';
const repo=process.cwd();
for(const id of ['orc-warrior','wood-elf-archer','hill-giant']){
 const pack=JSON.parse(fs.readFileSync('data/mobs/'+id+'.workshop-unit.json')),draft=pack.draft,bytes=fs.readFileSync(pack.model.file);
 const before=structuredClone(draft.assignments);
 assert.equal(await populateReactionDefaults({repo,bytes,draft}),true,id+' must be recognized as biped');
 for(const [slot,list] of Object.entries(before))if(list.length)assert.deepEqual(draft.assignments[slot],list);
 for(const [slot] of REACTION_SLOTS)assert.ok(draft.assignments[slot]?.length,slot);
 assert.equal(draft.assignments['hit-bow'].length,2);
 validateDraft(draft);
 draft.assignments['parry-two-impact']=[];
 const snapshot=JSON.stringify(draft);
 assert.equal(await populateReactionDefaults({repo,bytes,draft}),false);
 assert.equal(JSON.stringify(draft),snapshot,'Do not restore intentionally removed defaults');
 console.log('REACTION_DEFAULTS_PASS',id);
}
