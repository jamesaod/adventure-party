import fs from 'node:fs';import path from 'node:path';import {createHash} from 'node:crypto';import {fileURLToPath} from 'node:url';
import {importLibraryAnimations} from './native-workshop-animation-library.mjs';
import {semanticRoleForBoneName,ROLE_ALIASES} from '../js/humanoid-rig.mjs';
const repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
export async function buildTurnLayers(){
 const output=path.join(repo,'native/godot/generated/turn-layers.json');
 const manifest=JSON.parse(fs.readFileSync(path.join(repo,'.local/kevin-animations/manifest.json')));
 const catalog=JSON.parse(fs.readFileSync(path.join(repo,'native/godot/generated/manifest.json')));
 const packages=[...new Set(catalog.units.map(u=>u.packagePath).filter(Boolean))];
 const hash=createHash('sha256').update('turn-layer-v2');
 hash.update(fs.readFileSync(fileURLToPath(import.meta.url)));
 for(const file of packages){const pack=JSON.parse(fs.readFileSync(path.join(repo,file)));hash.update(fs.readFileSync(path.join(repo,pack.model.file)));}
 for(const file of [...packages,'js/kevin-animation-retarget.mjs','js/humanoid-rig.mjs','scripts/native-workshop-animation-library.mjs'])hash.update(fs.readFileSync(path.join(repo,file)));
 const selected=manifest.clips.filter(c=>c.pack==='melee'&&['Turn01_Left','Turn01_Right'].includes(c.name));
 hash.update(JSON.stringify(selected));
 for(const f of new Set(selected.map(c=>c.file)))hash.update(fs.readFileSync(path.join(repo,'.local/kevin-animations',f)));
 const key=hash.digest('hex');if(fs.existsSync(output)&&JSON.parse(fs.readFileSync(output)).key===key)return;
 const result={key,models:{},aliases:ROLE_ALIASES};
 for(const file of packages){
  const pack=JSON.parse(fs.readFileSync(path.join(repo,file))),bytes=fs.readFileSync(path.join(repo,pack.model.file)),sha=createHash('sha256').update(bytes).digest('hex');
  const sex=pack.draft.gender==='female'?'F':'M',entries=['Turn01_Left','Turn01_Right'].map(name=>selected.find(c=>c.sex===sex&&c.name===name));
  const imported=await importLibraryAnimations({repo,bytes,draft:{...pack.draft,clips:[]},source:'kevin',keys:entries.map(c=>c.sourceKey)});
  const clips={};
  for(let i=0;i<2;i++){
   const clip=imported.clips.find(c=>c.id===imported.ids[i]);
   const tracks=clip.data.tracks.filter(t=>t.type==='quaternion'&&/^(left|right)(UpperLeg|LowerLeg|Foot|Toe)$/.test(semanticRoleForBoneName(t.name.slice(0,t.name.lastIndexOf('.')))||''));
   if(tracks.length<6)throw Error('Incomplete lower-body turn '+file);
   clips[i===0?'left':'right']={duration:clip.duration,tracks:tracks.map(t=>({bone:t.name.slice(0,t.name.lastIndexOf('.')),times:t.times,values:t.values}))};
  }
  result.models[sha]={sex,clips};
  if(!result.generic){
   const THREE=await import('../assets/vendor/three/three.module.min.js');
   const gltf=JSON.parse(bytes.subarray(20,20+bytes.readUInt32LE(12)));
   const parents=new Map();gltf.nodes.forEach((n,i)=>(n.children||[]).forEach(c=>parents.set(c,i)));
   function global(i){const n=gltf.nodes[i],q=new THREE.Quaternion().fromArray(n.rotation||[0,0,0,1]);return parents.has(i)?global(parents.get(i)).multiply(q):q;}
   result.generic={};
   for(const [direction,clip] of Object.entries(clips))result.generic[direction]={duration:clip.duration,tracks:clip.tracks.map(t=>{
    const i=gltf.nodes.findIndex(n=>n.name===t.bone);if(i<0)throw Error('Missing donor rest '+t.bone);
    return {...t,role:semanticRoleForBoneName(t.bone),rest:gltf.nodes[i].rotation||[0,0,0,1],globalRest:global(i).toArray()};
   })};
  }
 }
 fs.writeFileSync(output,JSON.stringify(result));console.log('TURN_LAYERS_BUILT',Object.keys(result.models).length);
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url))await buildTurnLayers();
