// Only prepared numeric payloads are shared. Clips, tracks, bindings and actions
// stay private. Call before clipAction: interpolants retain these array references.
export function createAnimationArrayPool({maxEntries=8192,hash=hashBytes}={}){
 const buckets=new Map();let entries=0;
 function intern(array){
  if(!ArrayBuffer.isView(array)||array instanceof DataView||!array.byteLength)return array;
  const bytes=new Uint8Array(array.buffer,array.byteOffset,array.byteLength);
  const key=array.constructor.name+':'+array.length+':'+hash(bytes);
  const bucket=buckets.get(key)||[],live=[];let match;
  for(const ref of bucket){const candidate=ref.deref();if(!candidate){entries--;continue;}live.push(ref);
   if(!match){const other=new Uint8Array(candidate.buffer,candidate.byteOffset,candidate.byteLength);let equal=true;for(let i=0;i<bytes.length;i++)if(bytes[i]!==other[i]){equal=false;break;}if(equal)match=candidate;}
  }
  buckets.delete(key);
  if(!match){live.push(new WeakRef(array));entries++;}
  buckets.set(key,live);
  // Bound metadata as well as using weak payload references. Eviction never
  // changes live tracks; it only gives up a future sharing opportunity.
  while(entries>maxEntries&&buckets.size){const first=buckets.keys().next().value;entries-=buckets.get(first).length;buckets.delete(first);}
  return match||array;
 }
 return {intern,share(clip){for(const track of clip.tracks){track.times=intern(track.times);track.values=intern(track.values);}return clip;}};
}
function hashBytes(bytes){let hash=2166136261;for(let i=0;i<bytes.length;i++)hash=Math.imul(hash^bytes[i],16777619);return hash>>>0;}
export const preparedAnimationArrays=createAnimationArrayPool();
