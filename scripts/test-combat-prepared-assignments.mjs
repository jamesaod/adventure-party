import assert from 'node:assert/strict';
import {performance} from 'node:perf_hooks';
import {newDraft,assignClip,ACTION_SLOTS} from '../js/mob-workshop-core.mjs';
import {createWorkshopAnimationSelector} from '../js/workshop-animation-runtime.mjs';
const draft=newDraft();draft.clips=Array.from({length:80},(_,i)=>({id:'clip'+i,duration:3}));
const assignment={clipId:'clip79',start:0,end:3,speed:1,loop:false};
for(const slot of ['idle','move','one-handed-swing','death','cast'])assignClip(draft,slot,assignment);
assignClip(draft,'death',{...assignment,start:1});
draft.assignments.bow=[{...assignment,end:99}]; // Invalid own choice must retain fallback.
const prepared=createWorkshopAnimationSelector(draft,{preparedAssignments:true,random:()=>.8});
const live=createWorkshopAnimationSelector(draft,{random:()=>.8});
for(const alive of [true,false])for(const catalogItemId of ['longbow','crossbow','spear-1','flail','voulge-guisarme-1']){
 const a={alive,deathPresentationStartedAt:100,poseStartedAt:100,inventory:[{equipped:true,slot:'weapon',catalogItemId}]},b=structuredClone(a);
 for(const [slot] of ACTION_SLOTS)for(const walk of [undefined,.7])for(const now of [200,1800,5000])assert.deepEqual(prepared(a,slot,walk,now),live(b,slot,walk,now),slot);
}
const actor={alive:true,poseStartedAt:0,inventory:[]};
let reads=0;const clips=draft.clips;Object.defineProperty(draft,'clips',{get(){reads++;return clips;}});
for(let i=0;i<1000;i++)prepared(actor,'move',i/60,i*16);assert.equal(reads,0,'Prepared selection never revalidates clips');
live(actor,'move',.3,300);assert(reads>0,'Live resolver still validates');
assignClip(draft,'move',{...assignment,start:1});
assert.equal(live(actor,'move',0,0).time,1,'Editable callers observe replacement');
assert.equal(prepared(actor,'move',0,0).time,0,'Prepared asset retains its assigned selection');
assert.equal(createWorkshopAnimationSelector(draft,{preparedAssignments:true})(actor,'move',0,0).time,1,'Reload prepares fresh assignments');
function measure(select){const start=performance.now();for(let i=0;i<50000;i++)select(actor,'move',(i%100)/60,i*16);return performance.now()-start;}
measure(live);measure(prepared);const samples=Array.from({length:5},()=>({live:measure(live),prepared:measure(prepared)}));console.log('PASS prepared/live selection parity, invalid fallback, equipment, death, reload, zero hot-path clip validation; isolated 50k-selection timings',JSON.stringify(samples));
