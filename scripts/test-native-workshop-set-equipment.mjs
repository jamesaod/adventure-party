import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import {setWeaponCatalog,prepareSetEquipment} from './native-workshop-set-equipment.mjs';
const repo=process.cwd(),directory=await fs.mkdtemp(path.join(repo,'.local/set-equipment-test-'));
const pack=JSON.parse(await fs.readFile('data/mobs/orc-warrior.workshop-unit.json','utf8'));
const bytes=await fs.readFile(pack.model.file),before=JSON.stringify(pack.draft),catalog=setWeaponCatalog();
assert.equal(catalog.length,16);assert.equal(catalog.find(x=>x.id==='shield-orc').label,'1.0 Orc Shield');
const legacy=structuredClone(pack.draft);
legacy.equipment.main='spear';
const saved=JSON.stringify(legacy);
const pair=await prepareSetEquipment({repo,directory,bytes,draft:legacy,selection:{main:'spear',shield:'shield-orc'},setId:'one-handed-shield'});
for(const id of ['spear','shield-orc'])assert.ok(pair.equipment.some(d=>d.item===id),id);
assert.equal(JSON.stringify(legacy),saved);
console.log('Legacy spear and Orc Shield passed');
let flailFrames=0;
for(const item of catalog){
 const selection={main:'none',off:'none',shield:'none'};selection[item.kind==='shield'?'shield':'main']=item.id;
 const start=performance.now();
 const result=await prepareSetEquipment({repo,directory,bytes,draft:pack.draft,selection,setId:'one-handed-swing'});
 const descriptor=result.equipment.find(d=>d.item===item.id);assert.ok(descriptor,item.id);assert.ok(descriptor.bone);
 assert.equal(descriptor.matrix.length,16);assert.ok(descriptor.matrix.every(Number.isFinite));await fs.access(path.join(result.asset_root,descriptor.file));
 if(item.id==='flail'){flailFrames=Object.keys(descriptor.flail.frames).length;assert.ok(flailFrames>0);}
 assert.equal(JSON.stringify(pack.draft),before,'source draft preserved');
 console.log(item.id,Math.round(performance.now()-start)+'ms');
}
await assert.rejects(prepareSetEquipment({repo,directory,bytes,draft:pack.draft,selection:{main:'voulge-guisarme-1',shield:'shield-orc'},setId:'two-handed-spear'}),/other hand/);
console.log('SET_EQUIPMENT_RESULT PASS; catalog=16 flail clips='+flailFrames);
