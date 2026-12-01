// Source-cache ownership: acquire before cloning, release after the clone is complete.
export function createBudgetedAssetCache({maxEntries=8,maxBytes=128*1024*1024,measure,dispose}={}){
 if(!Number.isInteger(maxEntries)||maxEntries<0||!Number.isFinite(maxBytes)||maxBytes<0)throw Error('Invalid asset cache budget');
 const entries=new Map();let bytes=0,clock=0,evictions=0;
 function trim(){
  const unused=[...entries.values()].filter(e=>e.ready&&e.users===0).sort((a,b)=>a.used-b.used);
  for(const entry of unused){
   if(entries.size<=maxEntries&&bytes<=maxBytes)break;
   entries.delete(entry.key);bytes-=entry.bytes;evictions++;dispose(entry.value);
  }
 }
 return {
  async acquire(key,load){
   let entry=entries.get(key);
   if(!entry){
    entry={key,users:0,used:++clock,ready:false,bytes:0};entries.set(key,entry);
    entry.promise=Promise.resolve().then(load).then(value=>{
     const size=measure(value);
     if(!Number.isFinite(size)||size<0){dispose(value);throw Error('Invalid asset size estimate');}
     entry.value=value;entry.bytes=size;entry.ready=true;bytes+=size;return value;
    }).catch(error=>{if(entries.get(key)===entry)entries.delete(key);throw error;});
   }
   entry.users++;entry.used=++clock;
   try{
    const value=await entry.promise;let released=false;
    return {value,release(){if(released)return;released=true;entry.users--;entry.used=++clock;trim();}};
   }catch(error){entry.users--;trim();throw error;}
  },
  clear(){for(const entry of [...entries.values()])if(entry.ready&&entry.users===0){entries.delete(entry.key);bytes-=entry.bytes;dispose(entry.value);}},
  snapshot(){return {entries:entries.size,estimatedBytes:bytes,maxBytes,maxEntries,leased:[...entries.values()].reduce((n,e)=>n+e.users,0),evictions,overBudget:bytes>maxBytes||entries.size>maxEntries};}
 };
}
