import fs from 'node:fs';
import {resolveAssignment} from '../js/mob-workshop-core.mjs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {spawnSync} from 'node:child_process';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
function build(){const r=spawnSync(process.execPath,['scripts/build-godot-slice.mjs',root],{cwd:root,encoding:'utf8'});assert.equal(r.status,0,r.stderr);return JSON.parse(fs.readFileSync(path.join(root,'native/godot/generated/manifest.json')));}
const a=build(),b=build();assert.deepEqual(a,b,'Import must be deterministic');
for(const unit of a.units){
 const draft=JSON.parse(fs.readFileSync(path.join(root,unit.packagePath))).draft;
 for(const slot of ['idle','move'])assert.equal(unit.assignments[slot].clipId,resolveAssignment(draft,unit.combat.actionSlots[slot]).assignments[0].clipId,'Equipped locomotion differs from original resolver');
 assert.ok(unit.assignments[unit.combat.actionSlots.attack]);
 assert.equal(unit.combat.attackBudget.rate,1);
 const original=fs.readFileSync(path.join(root,unit.source.file)),generated=fs.readFileSync(path.join(root,'native/godot/generated',unit.id+'.glb'));
 assert.equal(hash(original),unit.source.sha256);assert.equal(hash(generated),unit.generatedSha256);
 const parse=buffer=>{const len=buffer.readUInt32LE(12);return {json:JSON.parse(buffer.subarray(20,20+len)),bin:buffer.subarray(28+len)};};
 const source=parse(original),target=parse(generated);
 assert.deepEqual(target.bin.subarray(0,source.bin.length),source.bin,'Original geometry/skin/texture bytes changed');
 for(const key of ['nodes','meshes','skins','materials','textures','images'])assert.deepEqual(target.json[key],source.json[key],key+' changed');
 assert.equal(target.json.animations.length,Object.keys(unit.assignments).length);
 for(const animation of target.json.animations){assert.ok(animation.channels.length>100);assert.equal(unit.references[animation.name].length,6);}
 assert.equal(unit.equipment.length,unit.id==='wood-elf-archer'?2:1);
 for(const variant of Object.values(unit.weaponVariants)){
  for(const slot of ['idle','move'])assert.equal(unit.assignments[variant.actions[slot]].clipId,resolveAssignment(draft,variant.combat.actionSlots[slot]).assignments[0].clipId);
  assert.equal(variant.combat.inventory.filter(i=>i.slot==='weapon'&&i.equipped).length,1);
  assert.equal(new Set(variant.combat.inventory.map(i=>i.catalogItemId)).size,variant.combat.inventory.length,'Duplicate possessions');
 }
 for(const equipment of Object.values(unit.weaponVariants).flatMap(v=>v.equipment)){
  const sourceBytes=fs.readFileSync(path.join(root,equipment.source)),generatedBytes=fs.readFileSync(path.join(root,'native/godot/generated',equipment.file));
  assert.equal(hash(sourceBytes),equipment.sha256);assert.equal(hash(generatedBytes),equipment.generatedSha256);
  const source=parse(sourceBytes),target=parse(generatedBytes);
  assert.deepEqual(source.bin,target.bin,'Equipment binary data changed');
  for(const image of source.json.images||[])delete image.name;
  for(const image of target.json.images||[])delete image.name;
  assert.deepEqual(source.json,target.json,'Equipment changed beyond image labels');
  assert.equal(equipment.matrix.length,16);assert.ok(equipment.matrix.every(Number.isFinite));
 }
}
console.log('PASS: deterministic import; source hashes; unchanged body and equipment geometry/texture bytes; equipped action variants; production pose reference landmarks; original main/back/shield attachment fits');
