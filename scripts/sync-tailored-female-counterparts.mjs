import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
const root=process.argv[2]||'.local/kevin-animations',file=path.join(root,'manifest.json');
const manifest=JSON.parse(fs.readFileSync(file)),pairs=[];
for(const male of manifest.clips.filter(c=>c.sex==='M'&&c.tailoredLibrary)){
 const expected=male.displayName==='< - Running One Handed Shield Forward'?'F - Running One Handed Shield Forward':male.displayName.replace(/^M\b/,'F');
 const female=manifest.clips.find(c=>c.sex==='F'&&c.pack===male.pack&&c.displayName===expected)
  ||manifest.clips.find(c=>c.sex==='F'&&c.pack===male.pack&&c.name===male.name);
 assert(female,'Missing female source: '+male.displayName);
 Object.assign(female,{displayName:expected,tailored:true,tailoredLibrary:true,category:male.category,attackType:male.attackType});
 assert.notEqual(female.sourceKey,male.sourceKey);
 assert.notEqual(female.file,male.file,'Counterpart must use its own female motion');
 for(const entry of [male,female]){
  const bytes=fs.readFileSync(path.join(root,entry.file)),json=JSON.parse(bytes.subarray(20,20+bytes.readUInt32LE(12)));
  assert(json.animations.some(a=>a.name===entry.name),'Missing source animation: '+entry.displayName);
 }
 pairs.push([male.displayName,female.displayName]);
}
fs.writeFileSync(file,JSON.stringify(manifest,null,2)+'\n');
console.log(JSON.stringify({verifiedPairs:pairs.length,pairs},null,2));
