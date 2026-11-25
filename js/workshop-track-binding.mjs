// Build once per loaded rig; duplicate names remain invalid binding targets.
export function createWorkshopTrackBinder(model){
 const targets=new Map();
 model.traverse(node=>{targets.set(node.name,targets.has(node.name)?null:node);});
 return clip=>{
  for(const track of clip.tracks){
   const dot=track.name.lastIndexOf('.'),name=track.name.slice(0,dot),node=targets.get(name);
   if(!node)throw Error('Workshop animation binding is missing or ambiguous: '+name);
   track.name=node.uuid+track.name.slice(dot);
  }
  return clip;
 };
}
