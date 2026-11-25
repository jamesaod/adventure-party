import assert from 'node:assert/strict';
import {newDraft,assignClip,validateDraft,resolveAssignment,ACTION_SLOTS,migrateAssignments} from '../js/mob-workshop-core.mjs';
import {WEAPON_ACTIONS} from '../js/workshop-action-slots.mjs';
import {createWorkshopAnimationSelector} from '../js/workshop-animation-runtime.mjs';
import {isWorkshopLocomotionClip} from '../js/workshop-grounding.mjs';
const d=newDraft();d.clips=['base','legacy','bow','crossbow','spear','polearm'].map(id=>({id,duration:2}));
const a=id=>({clipId:id,start:0,end:2,speed:1,mode:'animation',loop:true});
for(const slot of ['idle','move','one-handed-swing'])assignClip(d,slot,a('base'));
for(const [id] of WEAPON_ACTIONS){assert.equal(resolveAssignment(d,id+'-idle').source,'idle');assert.equal(resolveAssignment(d,id+'-move').source,'move');}
assert(!ACTION_SLOTS.some(([id])=>['armed-idle','armed-move','two-handed-thrust'].includes(id)));
d.assignments['armed-idle']=[a('legacy')];d.assignments['armed-move']=[a('legacy')];d.assignments['two-handed-thrust']=[a('legacy')];
assignClip(d,'bow-idle',a('bow'));validateDraft(d);
assert.equal(d.assignments['bow-idle'][0].clipId,'bow');
for(const slot of ['two-handed-spear','polearm','direct-fire-idle','direct-fire-move'])assert.equal(d.assignments[slot][0].clipId,'legacy');
assert.equal(d.assignments['armed-idle'],undefined);assert.equal(d.assignments['two-handed-thrust'],undefined);
const copy=structuredClone(d);migrateAssignments(d);assert.deepEqual(d,copy,'Migration is idempotent');
d.assignments['polearm'][0].start=.1;assert.equal(d.assignments['two-handed-spear'][0].start,0,'Migrated assignments are independent');
for(const [profile,clip] of [['bow','bow'],['direct-fire','crossbow'],['two-handed-spear','spear'],['polearm','polearm']])for(const kind of ['idle','move'])assignClip(d,profile+'-'+kind,a(clip));
const select=createWorkshopAnimationSelector(d),entity={alive:true,inventory:[{slot:'weapon',equipped:true,catalogItemId:'longbow'}]};
for(const [id,clip] of [['longbow','bow'],['crossbow','crossbow'],['spear-1','spear'],['voulge-guisarme-1','polearm']]){
 entity.inventory[0].catalogItemId=id;
 assert.equal(select(entity,'idle',undefined,500).assignment.clipId,clip);
 assert.equal(select(entity,'idle',2.5,500).assignment.clipId,clip);
 assert.equal(select(entity,'idle',2.5,500).time,.5);
 assert.equal(select(entity,'idle',undefined,500).key,select(entity,'idle',undefined,9500).key);
}
entity.inventory[0].equipped=false;assert.equal(select(entity,'idle',undefined,500).assignment.clipId,'base');
const giant={alive:true,treeHauler:{stage:'seek'},inventory:[{slot:'weapon',equipped:true}]};
assert.equal(select(giant,'idle',undefined,500).assignment.clipId,'base');giant.carriedTreeLog={};assert.equal(select(giant,'idle',undefined,500).assignment.clipId,'legacy');
delete d.assignments['two-handed-swing-move'];assert.equal(select(giant,'idle',.5,500).assignment.clipId,'base');
assert(isWorkshopLocomotionClip(d,{id:'crossbow',name:'Custom stance'}));
delete d.assignments.move;delete d.assignments['bow-move'];assert.equal(resolveAssignment(d,'bow-move').source,'t-pose','Movement never inherits an attack');
assignClip(d,'polearm-idle',{...a('polearm'),start:.3,mode:'pose'});assert.equal(d.assignments['polearm-idle'][0].end,.3);
console.log('PASS weapon idle/move fallback, legacy migration, spear/polearm split, equipment switching, tree pickup, looping, frozen idle and grounding');
