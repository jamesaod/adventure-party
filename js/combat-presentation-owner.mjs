// Handles are data-only; live actors and model frames remain in one local owner.
// Weak references do not extend an encounter's actor/model lifetime.
let nextScope=0;
const owners=new WeakMap();
export function presentationOwnerFor(renderer){
 let owner=owners.get(renderer);
 if(!owner){owner=createPresentationOwner();owners.set(renderer,owner);}
 return owner;
}
export function releasePresentationOwner(renderer){owners.get(renderer)?.reset();owners.delete(renderer);}
export function createPresentationOwner(){
 const scope=++nextScope;let generation=0,nextId=0,sent=0,received=0;
 let identities=new WeakMap();const records=new Map();
 const finalizer=new FinalizationRegistry(id=>records.delete(id));
 function register(value,kind){
  if(value==null)return null;
  let byKind=identities.get(value);if(!byKind){byKind=new Map();identities.set(value,byKind);}
  if(byKind.has(kind))return byKind.get(kind);
  const handle=Object.freeze({scope,generation,id:++nextId,kind});
  records.set(handle.id,{kind,reference:new WeakRef(value)});byKind.set(kind,handle);
  finalizer.register(value,handle.id);return handle;
 }
 function resolve(handle,kind){
  if(!handle||handle.scope!==scope||handle.generation!==generation||handle.kind!==kind)return undefined;
  const record=records.get(handle.id);return record?.kind===kind?record.reference.deref():undefined;
 }
 return {
  actor:value=>register(value,'actor'),model:value=>register(value,'model'),resolve,
  event(actor,type,payload){return {scope,generation,sequence:++sent,actor,type,payload};},
  receive(message,handlers){
   if(message.scope!==scope||message.generation!==generation||message.sequence<=received)return false;
   if(message.sequence!==received+1)throw Error('Presentation event sequence gap');
   const handler=handlers[message.type];if(typeof handler!=='function')throw Error('Unknown presentation event: '+message.type);
   const actor=resolve(message.actor,'actor');received=message.sequence;
   if(message.actor&&!actor)return false;
   handler(actor,message.payload);return true;
  },
  reset(){generation++;identities=new WeakMap();records.clear();sent=received=0;}
 };
}
