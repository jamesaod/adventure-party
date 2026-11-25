import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import {Quaternion} from '../assets/vendor/three/three.module.min.js';
const root=process.argv[2]||'.local/kevin-animations',manifestPath=path.join(root,'manifest.json');
const manifest=JSON.parse(fs.readFileSync(manifestPath));
const sources=['Rifle_Reload01','Rifle_Aim01','Rifle_Aim01_Shoot01'];
for(const sex of ['M','F']){
 const entries=sources.map(name=>manifest.clips.find(c=>c.sex===sex&&c.pack==='soldier'&&c.name===name));
 assert(entries.every(Boolean));assert(entries.every(e=>e.file===entries[0].file));
 const bytes=fs.readFileSync(path.join(root,entries[0].file)),size=bytes.readUInt32LE(12);
 const j=JSON.parse(bytes.subarray(20,20+size)),originalBin=bytes.subarray(28+size);let binary=Buffer.from(originalBin);
 const clips=sources.map(name=>j.animations.find(a=>a.name===name));assert(clips.every(Boolean));
 function values(index){const a=j.accessors[index],v=j.bufferViews[a.bufferView],n={SCALAR:1,VEC3:3,VEC4:4}[a.type];assert.equal(a.componentType,5126);assert(n);return Array.from({length:a.count},(_,i)=>Array.from({length:n},(_,k)=>originalBin.readFloatLE((v.byteOffset||0)+(a.byteOffset||0)+i*(v.byteStride||n*4)+k*4)));}
 function add(rows,type){const flat=rows.flat(),b=Buffer.alloc(flat.length*4);flat.forEach((v,i)=>{assert(Number.isFinite(v));b.writeFloatLE(v,i*4);});const offset=binary.length;binary=Buffer.concat([binary,b]);const bufferView=j.bufferViews.push({buffer:0,byteOffset:offset,byteLength:b.length})-1;return j.accessors.push({bufferView,componentType:5126,count:rows.length,type,...(type==='SCALAR'?{min:[flat[0]],max:[flat.at(-1)]}:{})})-1;}
 const duration=entries[0].duration+1+entries[2].duration,starts=[0,entries[0].duration,entries[0].duration+1],lengths=[entries[0].duration,1,entries[2].duration];
 const times=[...new Set([...Array.from({length:Math.ceil(duration*60)},(_,i)=>i/60),...starts,duration])].sort((a,b)=>a-b).filter(t=>t<=duration);
 const animation={name:sex+' - Crossbow sequence',channels:[],samplers:[]},input=add(times.map(t=>[t]),'SCALAR');
 const keys=new Map();for(const clip of clips)for(const c of clip.channels)keys.set(c.target.node+':'+c.target.path,c.target);
 function mix(a,b,t,rotation){return rotation?new Quaternion().fromArray(a).slerp(new Quaternion().fromArray(b),t).normalize().toArray():a.map((v,i)=>v+(b[i]-v)*t);}
 for(const target of keys.values()){
  assert(['translation','rotation','scale'].includes(target.path));
  const rotation=target.path==='rotation',tracks=clips.map(clip=>{const c=clip.channels.find(c=>c.target.node===target.node&&c.target.path===target.path);if(!c)return null;const s=clip.samplers[c.sampler];assert(!s.interpolation||['LINEAR','STEP'].includes(s.interpolation));return {times:values(s.input).flat(),values:values(s.output),step:s.interpolation==='STEP'};});
  function sample(seg,t){const track=tracks[seg];if(!track)return j.nodes[target.node][target.path]||(rotation?[0,0,0,1]:target.path==='scale'?[1,1,1]:[0,0,0]);let i=0;while(i+1<track.times.length&&track.times[i+1]<=t)i++;if(i+1===track.times.length||track.step)return track.values[i];const amount=Math.max(0,(t-track.times[i])/(track.times[i+1]-track.times[i]));return mix(track.values[i],track.values[i+1],amount,rotation);}
  const output=times.map(t=>{const seg=t>=starts[2]?2:t>=starts[1]?1:0,local=t-starts[seg];let value=sample(seg,local);if(seg&&local<.1)value=mix(sample(seg-1,lengths[seg-1]),value,local/.1,rotation);if(rotation)assert(Math.abs(Math.hypot(...value)-1)<.001);return value;});
  const sampler=animation.samplers.push({input,output:add(output,rotation?'VEC4':'VEC3'),interpolation:'LINEAR'})-1;animation.channels.push({sampler,target});
 }
 assert(binary.subarray(0,originalBin.length).equals(originalBin));j.animations=[animation];j.buffers[0].byteLength=binary.length;
 let json=Buffer.from(JSON.stringify(j));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)]);binary=Buffer.concat([binary,Buffer.alloc((4-binary.length%4)%4)]);
 const header=Buffer.alloc(20);header.write('glTF');header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+binary.length,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);const bh=Buffer.alloc(8);bh.writeUInt32LE(binary.length);bh.writeUInt32LE(0x004e4942,4);
 const file='tailored-crossbow-sequence-'+sex+'.glb';fs.writeFileSync(path.join(root,file),Buffer.concat([header,json,bh,binary]));
 const sourceKey=sex+':combined:crossbow-sequence-v1',entry={...entries[0],name:animation.name,displayName:animation.name,file,sourceKey,duration,fps:60,frames:[1,1+duration*60],category:'ranged',attackType:'crossbow',tailored:true,tailoredLibrary:true,derivedFrom:sources,source:'combined/crossbow-sequence/'+sex,composition:{segments:sources.map((name,i)=>({name,start:starts[i],duration:lengths[i]})),transitionSeconds:.1}};
 const previous=manifest.clips.findIndex(c=>c.sourceKey===sourceKey);if(previous<0)manifest.clips.push(entry);else manifest.clips[previous]=entry;
 console.log(JSON.stringify({name:entry.name,duration,aimSeconds:1,channels:animation.channels.length,keys:times.length,file}));
}
fs.writeFileSync(manifestPath,JSON.stringify(manifest,null,2)+'\n');
