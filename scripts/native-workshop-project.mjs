import {isReactionSlot} from '../js/reaction-animation-slots.mjs';
import {nativeLoadoutDrafts} from './native-loadouts.mjs';
// Editable native Workshop library. Originals and immutable revisions are separate
// from derived Godot assets. No writes to the browser catalog or published packages.
import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash,randomUUID} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import {validateWorkshopProject} from '../js/mob-workshop-project.mjs';
import {validateWorkshopGlb} from '../js/workshop-glb.mjs';
import {readWorkshopArchive} from './publish-workshop-unit.mjs';
import {zipSync,strToU8} from '../assets/vendor/three/addons/libs/fflate.module.js';
import {workshopRuntimeSupport} from '../js/workshop-runtime-support.mjs';
import {buildNativeUnits} from './build-godot-slice.mjs';
const hash=b=>createHash('sha256').update(b).digest('hex');
const json=o=>Buffer.from(JSON.stringify(o)+'\n');
function idCheck(id){if(!/^[a-z0-9][a-z0-9-]{1,79}$/.test(id||''))throw Error('Invalid stable MOB ID');return id;}
function inside(root,relative){const result=path.resolve(root,relative);if(!result.startsWith(path.resolve(root)+path.sep))throw Error('Path escapes library');return result;}
async function atomic(file,bytes){await fs.mkdir(path.dirname(file),{recursive:true});const tmp=file+'.'+randomUUID()+'.tmp';try{await fs.writeFile(tmp,bytes,{flag:'wx'});await fs.rename(tmp,file);}finally{await fs.unlink(tmp).catch(e=>{if(e.code!=='ENOENT')throw e;});}}
async function immutable(file,bytes){await fs.mkdir(path.dirname(file),{recursive:true});try{await fs.writeFile(file,bytes,{flag:'wx'});}catch(e){if(e.code!=='EEXIST')throw e;if(!Buffer.from(await fs.readFile(file)).equals(Buffer.from(bytes)))throw Error('Immutable content mismatch: '+file);}}
async function locked(directory,fn){await fs.mkdir(directory,{recursive:true});const lock=path.join(directory,'write.lock');const handle=await fs.open(lock,'wx');try{return await fn();}finally{await handle.close();await fs.unlink(lock);}}
function check(pack,bytes){idCheck(pack.id);if(pack.schema!=='adventure-party.workshop-unit'||pack.version!==1)throw Error('Unsupported package');if(hash(bytes)!==pack.model.sha256)throw Error('Model checksum mismatch');validateWorkshopProject({draft:pack.draft,files:{'model.bin':bytes}});if(/\.glb$/i.test(pack.model.file))validateWorkshopGlb(bytes);}
export async function openNativeProject(library,id){
 const directory=inside(library,idCheck(id)),head=JSON.parse(await fs.readFile(path.join(directory,'head.json'),'utf8'));
 if(!/^[a-f0-9]{64}$/.test(head.revision))throw Error('Invalid revision');
 const raw=await fs.readFile(path.join(directory,'revisions',head.revision+'.json'));
 if(hash(raw)!==head.revision)throw Error('Draft checksum mismatch');
 const pack=JSON.parse(raw),bytes=await fs.readFile(path.join(directory,'models',pack.model.sha256+'.bin'));
 if(pack.id!==id)throw Error('Project identity mismatch');check(pack,bytes);
 return {directory,revision:head.revision,pack,bytes};
}
export async function saveNativeProject(library,id,pack,bytes,{expectedRevision=null,original=null}={}){
 idCheck(id);if(pack.id!==id)throw Error('Cannot change stable MOB identity');check(pack,bytes);
 const directory=inside(library,id);
 return locked(directory,async()=>{
  let head=null;try{head=JSON.parse(await fs.readFile(path.join(directory,'head.json'),'utf8'));}catch(e){if(e.code!=='ENOENT')throw e;}
  if((head?.revision??null)!==expectedRevision)throw Error('Draft changed; reopen before saving');
  const raw=json(pack),revision=hash(raw);
  await immutable(path.join(directory,'models',pack.model.sha256+'.bin'),bytes);
  if(original)await immutable(path.join(directory,'original',hash(original)+'.source'),original);
  await immutable(path.join(directory,'revisions',revision+'.json'),raw);
  if(head?.revision!==revision)await atomic(path.join(directory,'head.json'),json({id,revision,previous:head?.revision??null}));
  return {id,revision,changed:head?.revision!==revision,directory};
 });
}
export async function importNativeRepository({repo,library,id}){
 idCheck(id);const raw=await fs.readFile(inside(repo,'data/mobs/'+id+'.workshop-unit.json')),pack=JSON.parse(raw);
 const bytes=await fs.readFile(inside(repo,pack.model.file));
 return saveNativeProject(library,id,pack,bytes,{original:raw});
}
export async function importNativeArchive({library,zip,id}){
 const archive=await readWorkshopArchive(zip);idCheck(id);
 const sourceId=archive.draft.publishedSource?.id;if(sourceId&&sourceId!==id)throw Error('Archive identity differs from requested MOB');
 const pack={schema:'adventure-party.workshop-unit',version:1,id,name:archive.draft.name,draft:archive.draft,model:{file:`assets/workshop-units/${id}/${archive.hash}.${archive.extension}`,sha256:archive.hash},mob:{encounterEnabled:true,revision:1}};
 return saveNativeProject(library,id,pack,archive.bytes,{original:archive.source});
}
export function nativeWorkshopLimitations(draft){
 const notes=['Original weapon choice, target memory, elven bow positioning and targeting are connected. Spell/caster and area-hazard decisions await their effects migration.','Saved morale and panic/escape state are connected. The original browser has no automatic casualty morale trigger for these orc/elf units; its group check is Kobold-specific.'];
 if(Object.entries(draft.assignments||{}).some(([slot,a])=>slot!=='death'&&!isReactionSlot(slot)&&a.length>1))notes.push('Non-death actions use the first resolved assignment, matching the original selector.');
 if(draft.raceId==='elf')notes.push('Elf bow and sword bonuses are supported; sleep/charm resistance awaits the spell migration.');
 return notes;
}
export function nativeWorkshopIssues(draft){
 const reasons=[...workshopRuntimeSupport(structuredClone(draft)).reasons];
 if(draft.equipment?.off&&draft.equipment.off!=='none')reasons.push('Native off-hand weapon actions are not connected yet');
 const c=draft.creature||{};
 if(c.spells?.length)reasons.push('Native Workshop spell import is not connected yet');
 if(c.attacks?.length)reasons.push('Native natural-attack routines are not connected yet');
 if(c.traits?.length||c.combat?.magicResistance)reasons.push('Native authored traits/magic resistance are not connected yet');
 if(c.body?.footprint>1||['fly','swim','climb','burrow'].some(k=>c.body?.[k]>0))reasons.push('Native special movement/footprints are not connected yet');
 try{nativeLoadoutDrafts(draft);}catch(error){reasons.push(error.message);}
 if(draft.stats?.str!==10)reasons.push('Native base attack ability derivation is not connected for Strength other than 10');
 return reasons;
}
export async function exportNativeArchive({library,id,file}){
 const p=await openNativeProject(library,id);
 const bytes=zipSync({'workshop.json':strToU8(JSON.stringify(p.pack.draft)),'model.bin':new Uint8Array(p.bytes)},{level:1});
 await fs.writeFile(file,bytes,{flag:'wx'});return {id,revision:p.revision,file};
}
export async function compileNativeProject({repo,library,id,preview=false,previewPack=null,previewBytes=null}){
 const project=await openNativeProject(library,id);
 if(previewPack){if(!preview)throw Error("Unsaved drafts are preview-only");check(previewPack,previewBytes||project.bytes);project.pack=previewPack;project.bytes=previewBytes||project.bytes;}
 const reasons=nativeWorkshopIssues(project.pack.draft);if(!preview&&reasons.length)throw Error(reasons.join("; "));
 // A failed build never replaces the current generated revision.
 return locked(project.directory,async()=>{
  const head=JSON.parse(await fs.readFile(path.join(project.directory,'head.json'),'utf8'));
  if(head.revision!==project.revision)throw Error('Draft changed before conversion');
  const generation=project.revision.slice(0,16)+'-'+randomUUID();
  const out=path.join(project.directory,'generated',generation);
  const manifest=await buildNativeUnits({repo,out,preview,units:[{id,pack:project.pack,modelBytes:project.bytes}]});
  const warnings=Object.entries(project.pack.draft.assignments||{}).filter(([slot,a])=>slot!=='death'&&!isReactionSlot(slot)&&Array.isArray(a)&&a.length>1).map(([slot,a])=>`${slot}: native preview currently selects the first of ${a.length} assignments; all authored alternatives remain in the editable project`);
  const result={id,revision:project.revision,generation,preview,manifest:path.join(out,'manifest.json'),warnings};
  await atomic(path.join(project.directory,preview?'preview.json':'generated.json'),json(result));
  return {...result,definition:manifest.units[0]};
 });
}
if(process.argv[1]&&path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const [command,library,id,input]=process.argv.slice(2),repo=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
 let result;
 if(command==='import')result=await importNativeRepository({repo,library,id});
 else if(command==='import-zip')result=await importNativeArchive({library,id,zip:input});
 else if(command==='checkout'){const p=await openNativeProject(library,id);await fs.writeFile(input,json({revision:p.revision,pack:p.pack}),{flag:'wx'});result={id,file:input,revision:p.revision};}
 else if(command==='save'){const edit=JSON.parse(await fs.readFile(input,'utf8')),p=await openNativeProject(library,id);result=await saveNativeProject(library,id,edit.pack,p.bytes,{expectedRevision:edit.revision});}
 else if(command==='export')result=await exportNativeArchive({library,id,file:input});
 else if(command==='build')result=await compileNativeProject({repo,library,id});
 else if(command==='inspect'){const p=await openNativeProject(library,id);result={id,revision:p.revision,name:p.pack.name,clips:p.pack.draft.clips.length,model:p.pack.model};}
 else throw Error('Usage: native-workshop-project.mjs import|import-zip|build|inspect LIBRARY ID [ZIP]');
 console.log(JSON.stringify(result,null,2));
}
