// A target owns a lease, never a strong reference back from its cleanup token.
export function createSharedResourceOwner({Finalizer=globalThis.FinalizationRegistry}={}){
 const targets=new WeakMap(),counts=new Map();let leases=0;
 function release(token){
  if(token.released)return;token.released=true;leases--;
  for(const resource of token.resources){
   const entry=counts.get(resource);if(--entry.references)continue;
   counts.delete(resource);
   if(entry.owned)resource.dispose();
  }
  token.resources.clear();
 }
 const finalizer=typeof Finalizer==='function'?new Finalizer(release):null;
 return {
  track(target,{owned=[],borrowed=[]}={}){
   if(targets.has(target))return;
   const ownership=new Set(owned),resources=new Set([...owned,...borrowed]);
   for(const resource of resources){
    if(!resource||typeof resource.dispose!=='function')throw Error('Invalid owned GPU resource');
   }
   for(const resource of resources){
    const entry=counts.get(resource)||{references:0,owned:false};
    entry.references++;entry.owned ||= ownership.has(resource);counts.set(resource,entry);
   }
   const token={resources,released:false};leases++;targets.set(target,token);finalizer?.register(target,token,token);
  },
  release(target){const token=targets.get(target);if(!token)return;targets.delete(target);finalizer?.unregister(token);release(token);},
  snapshot(){return {leases,resources:counts.size};}
 };
}
