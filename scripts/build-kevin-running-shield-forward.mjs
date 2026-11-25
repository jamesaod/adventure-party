import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
const root=process.argv[2]||'.local/kevin-animations';
function read(name){const bytes=fs.readFileSync(path.join(root,name)),size=bytes.readUInt32LE(12);return {json:JSON.parse(bytes.subarray(20,20+size)),bin:bytes.subarray(28+size),bytes};}
const sex=process.argv[3]||'M';assert(['M','F'].includes(sex));
const base=read('melee-'+sex+'-03.glb'),donor=read('melee-'+sex+'-00.glb');
const name=sex+' - Running One Handed Shield Forward',roles=['B-shoulder.L','B-upperArm.L','B-forearm.L','B-hand.L'];
const source=base.json.animations.find(a=>a.name==='Run01_Forward [RM]'),bow=donor.json.animations.find(a=>a.name==='CombatIdle1H01');assert(source&&bow);
const manifest=JSON.parse(fs.readFileSync(path.join(root,'manifest.json'))),entry=manifest.clips.find(c=>c.sex===sex&&c.pack==='melee'&&c.name===source.name);assert(entry);
const j=structuredClone(base.json),animation=structuredClone(source);j.animations=[animation];animation.name=name;
let binary=Buffer.from(base.bin);
function add(values,type,count){const b=Buffer.alloc(values.length*4);values.forEach((v,i)=>b.writeFloatLE(v,i*4));const pad=(4-binary.length%4)%4;if(pad)binary=Buffer.concat([binary,Buffer.alloc(pad)]);const offset=binary.length;binary=Buffer.concat([binary,b]);const view=j.bufferViews.push({buffer:0,byteOffset:offset,byteLength:b.length})-1;return j.accessors.push({bufferView:view,componentType:5126,count,type,...(type==='SCALAR'?{min:[values[0]],max:[values.at(-1)]}:{})})-1;}
const times=add([0,entry.duration],'SCALAR',2),report=[];
for(const bone of roles){
 const node=j.nodes.findIndex(n=>n.name===bone),dn=donor.json.nodes.findIndex(n=>n.name===bone);assert(node>=0&&dn>=0);
 for(const property of ['rotation','translation','scale'])assert.deepEqual(j.nodes[node][property],donor.json.nodes[dn][property],bone+' rest '+property);
 const channel=bow.channels.find(c=>c.target.node===dn&&c.target.path==='rotation');assert(channel,bone+' donor track');const sampler=bow.samplers[channel.sampler];assert(sampler.interpolation!=='CUBICSPLINE');
 const accessor=donor.json.accessors[sampler.output],view=donor.json.bufferViews[accessor.bufferView];assert.equal(accessor.componentType,5126);assert.equal(accessor.type,'VEC4');const offset=(view.byteOffset||0)+(accessor.byteOffset||0),q=Array.from({length:4},(_,i)=>donor.bin.readFloatLE(offset+i*4));assert(Math.abs(Math.hypot(...q)-1)<1e-4);
 const target=animation.channels.find(c=>c.target.node===node&&c.target.path==='rotation');assert(target,bone+' base track');target.sampler=animation.samplers.push({input:times,output:add([...q,...q],'VEC4',2),interpolation:'LINEAR'})-1;report.push({bone,quaternion:q});
}
// Prove all other animated channels and the original geometry bytes are unchanged.
for(const c of animation.channels)if(!(roles.includes(j.nodes[c.target.node].name)&&c.target.path==='rotation'))assert.deepEqual(c,source.channels.find(x=>x.target.node===c.target.node&&x.target.path===c.target.path));
assert(binary.subarray(0,base.bin.length).equals(base.bin));
j.buffers[0].byteLength=binary.length;let json=Buffer.from(JSON.stringify(j));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);binary=Buffer.concat([binary,Buffer.alloc((4-binary.length%4)%4)]);const header=Buffer.alloc(20);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+binary.length,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);const bh=Buffer.alloc(8);bh.writeUInt32LE(binary.length);bh.writeUInt32LE(0x004e4942,4);const output=Buffer.concat([header,json,bh,binary]);
const file='tailored-running-one-handed-shield-forward-'+sex+'.glb',sourceKey=sex+':combined:running-one-handed-shield-forward-v1';
fs.writeFileSync(path.join(root,file),output);
const combined={...entry,name,displayName:name,file,sourceKey,tailored:true,tailoredLibrary:true,category:'movement',attackType:'one-hand',derivedFrom:['Run01_Forward [RM]','CombatIdle1H01'],source:'combined/running-one-handed-shield-forward/'+sex,composition:{poseTime:0,bones:roles}};
const previous=manifest.clips.findIndex(c=>c.sourceKey===sourceKey);if(previous>=0)manifest.clips[previous]=combined;else manifest.clips.push(combined);
fs.writeFileSync(path.join(root,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');
console.log(JSON.stringify({name,file,duration:entry.duration,sha256:createHash('sha256').update(output).digest('hex'),leftArm:report,checks:'Same rest transforms; unchanged non-left-arm channels and geometry; normalized donor rotations'},null,2));
