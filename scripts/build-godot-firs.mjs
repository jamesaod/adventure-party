// Restore the five authored SpeedTree firs; normalize units, not shape.
import fs from 'node:fs';import path from 'node:path';import assert from 'node:assert/strict';import {createHash} from 'node:crypto';
const SCALE=1.5/3.048,sourceToWorld=.18*240/210/64*1.5,conversion=sourceToWorld/SCALE;
for(let i=1;i<=5;i++){
 const id='fir-'+String(i).padStart(2,'0'),source='assets/terrain/treeit-firs/models/'+id+'.gltf',g=JSON.parse(fs.readFileSync(source)),out='native/godot/generated/firs/'+id;fs.mkdirSync(out,{recursive:true});
 const buffers=g.buffers.map(b=>fs.readFileSync(path.resolve(path.dirname(source),b.uri.split('?')[0]))),seen=new Set();
 for(const mesh of g.meshes)for(const p of mesh.primitives){const k=p.attributes.POSITION;if(seen.has(k))continue;seen.add(k);const a=g.accessors[k],v=g.bufferViews[a.bufferView];assert(a.componentType===5126&&a.type==='VEC3');for(let j=0;j<a.count;j++)for(let c=0;c<3;c++){const offset=(v.byteOffset||0)+(a.byteOffset||0)+j*(v.byteStride||12)+c*4;buffers[v.buffer].writeFloatLE(buffers[v.buffer].readFloatLE(offset)*conversion,offset);}for(const key of ['min','max'])if(a[key])a[key]=a[key].map(v=>v*conversion);}
 for(let k=0;k<buffers.length;k++){g.buffers[k].uri=id+'-metres-'+k+'.bin';fs.writeFileSync(out+'/'+g.buffers[k].uri,buffers[k]);}
 for(const image of g.images){const file=path.resolve(path.dirname(source),image.uri.split('?')[0]);image.uri=path.basename(file);fs.copyFileSync(file,out+'/'+image.uri);}
 for(const material of g.materials)if(material.alphaMode==='MASK')material.pbrMetallicRoughness.baseColorFactor=[.5,.5,.5,1];
 g.extras={source,sourceSha256:createHash('sha256').update(fs.readFileSync(source)).digest('hex'),sourceToMetres:conversion,worldScale:SCALE};fs.writeFileSync(out+'/tree.gltf',JSON.stringify(g));
 console.log('FIR_IMPORT',id,g.meshes.flatMap(m=>m.primitives).reduce((n,p)=>n+g.accessors[p.attributes.POSITION].count/3,0));
}
