import assert from 'node:assert/strict';
import {assignedFlailRows,matchingFlailRow,contextualAssignment,animationRangeKey} from '../js/workshop-animation-context.mjs';
import {newDraft,resolveAssignment} from '../js/mob-workshop-core.mjs';
const d=newDraft();d.equipment.main='flail';d.equipment.shield='shield-orc';
const a=(clipId,start=0)=>({clipId,start,end:1,speed:1,loop:true});
d.clips=['move','attack','bow','two','death1','death2','cast'].map(id=>({id,name:id,duration:2}));
d.assignments={'move':[a('move')],'one-handed-swing':[a('attack')],'one-handed-shield':[a('attack',.1)],bow:[a('bow')],'two-handed-swing':[a('two')],death:[a('death1'),a('death2')],cast:[a('cast')]};
const rows=assignedFlailRows(d,resolveAssignment);
for(const [slot,list] of Object.entries(d.assignments))for(const [i,entry]of list.entries())assert(rows.some(r=>r.id===slot+':'+i&&r.assignment===entry),'Every selected slot and variation must bake: '+slot);
assert.equal(contextualAssignment(d,'attack').start,.1,'Shield assignment wins for a flail with shield');
assert(matchingFlailRow(d,resolveAssignment,a('attack',.1)));
assert.equal(matchingFlailRow(d,resolveAssignment,{...a('attack',.1),speed:2}),null,'Different speed must not reuse a bake');
assert.equal(matchingFlailRow(d,resolveAssignment,a('attack',.2)),null,'Different trim must not reuse a bake');
for(const main of ['longbow','two-handed-sword','hand-axe','none']){d.equipment.main=main;assert.equal(matchingFlailRow(d,resolveAssignment,a('attack')),null,'No flail overlay on '+main);}
d.assignments.bow=[a('attack',.3)];d.equipment.main='longbow';assert.equal(contextualAssignment(d,'attack').start,.3);
d.assignments['two-handed-swing']=[a('attack',.4)];d.equipment.main='two-handed-sword';assert.equal(contextualAssignment(d,'attack').start,.4);
assert.equal(animationRangeKey(a('move')),animationRangeKey({...a('move'),mode:'animation'}));
assert.notEqual(animationRangeKey(a('move')),animationRangeKey({...a('move'),mode:'pose'}));
console.log('PASS all assigned flail rows/variations, weapon-aware assignments, exact range matching, non-flail exclusion and frozen pose distinction');
