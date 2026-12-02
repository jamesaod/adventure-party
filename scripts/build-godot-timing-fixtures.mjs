import fs from 'node:fs';
// Evaluate the existing pure browser timing function against exported assignments.
const source=fs.readFileSync('js/workshop-animation-runtime.mjs','utf8');
const body=source.match(/export function workshopAttackTiming\(draft,slot\)\{([\s\S]*?)\n\}/)?.[1];
if(!body)throw Error('Browser timing function changed');
const timing=new Function('draft','slot','resolveAssignment',body);
const manifest=JSON.parse(fs.readFileSync('native/godot/generated/manifest.json','utf8'));
const cases=[];
for(const unit of manifest.units)for(const slot of ['one-handed-swing','bow']){
 const a=unit.assignments[slot];if(!a)continue;
 cases.push({id:unit.id,slot,assignment:a,expected:timing({assignments:unit.assignments},slot,(draft,key)=>({assignments:[draft.assignments[key]]}))});
}
fs.writeFileSync('native/godot/generated/timing-fixtures.json',JSON.stringify(cases,null,2)+'\n');
console.log('Browser timing fixtures:',cases.length);
