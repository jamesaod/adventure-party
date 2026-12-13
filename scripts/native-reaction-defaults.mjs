import {animationCatalog,importLibraryAnimations} from './native-workshop-animation-library.mjs';
import {semanticRoleForBoneName} from '../js/humanoid-rig.mjs';
import {REACTION_DEFINITIONS} from '../js/reaction-animation-slots.mjs';
export async function populateReactionDefaults({repo,bytes,draft}){
 if(draft.reactionDefaultsVersion===1)return false;
 if(bytes.toString('ascii',0,4)!=='glTF')return false;
 const gltf=JSON.parse(bytes.subarray(20,20+bytes.readUInt32LE(12)));
 const roles=new Set((gltf.skins||[]).flatMap(s=>s.joints).map(i=>semanticRoleForBoneName(gltf.nodes[i].name||'')));
 if(!['leftUpperLeg','rightUpperLeg','leftUpperArm','rightUpperArm'].every(role=>roles.has(role)))return false;
 const {kevin,errors}=await animationCatalog(repo);if(!kevin.length)throw Error('Reaction library unavailable: '+errors.join('; '));
 const sex=draft.gender==='female'?'F':'M';const needed=[];
 for(const [slot,,pack,names] of REACTION_DEFINITIONS){
  if(draft.assignments[slot]?.length)continue;
  const entries=names.map(name=>kevin.find(c=>c.sex===sex&&c.pack===pack&&c.name===name));
  if(entries.some(c=>!c))throw Error('Missing reaction defaults for '+slot);
  needed.push({slot,entries});
 }
 if(needed.length){
  const keys=needed.flatMap(n=>n.entries.map(c=>c.sourceKey));
  const imported=await importLibraryAnimations({repo,bytes,draft,source:'kevin',keys});
  draft.clips=imported.clips;
  for(const {slot,entries} of needed)draft.assignments[slot]=entries.map(entry=>{
   const clip=draft.clips.find(c=>c.sourceLibrary==='kevin'&&c.sourceKey===entry.sourceKey);
   return {clipId:clip.id,start:0,end:clip.duration,speed:1,loop:slot.endsWith('-hold'),mode:'animation'};
  });
 }
 draft.reactionDefaultsVersion=1;return true;
}
