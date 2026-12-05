// Deduplication is local to one draw, never shared between actors or frames.
// Traverse afresh so attachment/material changes cannot leave stale bindings.
export function visitCombatMaterials(root,bind,{unique=false}={}){
 const seen=unique?new Set():null;
 root.traverse(object=>{if(!object.isMesh)return;
  for(const material of Array.isArray(object.material)?object.material:[object.material]){
   if(seen?.has(material))continue;
   seen?.add(material);bind(material);
  }
 });
}
