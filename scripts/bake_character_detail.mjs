// Run from repo root after export_character_detail.gd. Only the .bin remaps ship.
import fs from 'node:fs';
import {MeshoptSimplifier as opt} from '../.local/meshopt/package/meshopt_simplifier.module.js';
await opt.ready;
const dir='native/godot/creator/detail';
fs.mkdirSync(dir,{recursive:true});
// Only faces have combat remaps. Ignore stale haircut dumps.
const requested = new Set(process.argv.slice(2));
const input = process.env.AP_DETAIL_DIR || '.local';
for(const file of fs.readdirSync(input).filter(f=>/^detail_face\d+\.raw$/.test(f))){
  const tag=file.slice(7,-4);
  if(requested.size && !requested.has(tag))continue;
  const bytes=fs.readFileSync(input+'/'+file);
  const raw=new Uint32Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/4);
  let offset=1,source=0,result=0;
  const packed=[raw[0]];
  for(let s=0;s<raw[0];s++){
    const n=raw[offset++],count=raw[offset++];
    const xyz=new Float32Array(raw.buffer,raw.byteOffset+offset*4,n*3);
    offset+=3*n;
    const original=count?raw.slice(offset,offset+count):Uint32Array.from({length:n},(_,i)=>i);
    offset+=count;
    const index=original.slice();
    // Recover connectivity lost to split normals and unindexed SurfaceTools.
    const match=new Map();
    for(let i=0;i<index.length;i++){
      const id=index[i],key=xyz.subarray(3*id,3*id+3).join(',');
      if(!match.has(key))match.set(key,id);
      index[i]=match.get(key);
    }
    const target=s===0?3000:340;
    let ids;
    if(index.length<=Math.max(600,target*3))ids=original;
    else {
      // Keep the original boundary of the fitted neck and the eye openings.
      const welded=Uint32Array.from(match.values());
      const remap=new Map(Array.from(welded,(v,i)=>[v,i]));
      const coords=Float32Array.from({length:welded.length*3},(_,i)=>xyz[3*welded[Math.floor(i/3)]+i%3]);
      [ids]=opt.simplify(index.map(x=>remap.get(x)),coords,3,target*3,.12,['LockBorder']);
      ids=ids.map(x=>welded[x]);
      if(!ids.length||ids.length>=original.length)ids=original;
    }
    if(ids.some(x=>x>=n)||!ids.length||ids.length%3)throw Error(tag);
    source+=original.length/3;result+=ids.length/3;
    const used=Array.from(new Set(ids)),map=new Map(used.map((v,k)=>[v,k]));
    packed.push(n,count,used.length,ids.length);
    for(const v of used)packed.push(v);
    for(const v of ids)packed.push(map.get(v));
  }
  fs.writeFileSync(dir+'/'+tag+'.bin',Buffer.from(Uint32Array.from(packed).buffer));
  console.log(tag,source,result);
}
