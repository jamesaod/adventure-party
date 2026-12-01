export function createDiagnosticLog({now=()=>performance.now(),limit=256}={}){
 const entries=[],active=new Map();let serial=0;
 const clean=value=>{try{return JSON.parse(JSON.stringify(value,(_,v)=>typeof v==='string'?v.slice(0,1200):v));}catch{return {message:'Unserializable diagnostic detail'};}};
 const record=(type,detail={})=>{entries.push({at:Math.round(now()),type,detail:clean(detail)});if(entries.length>limit)entries.shift();};
 const error=(reason,stage='runtime')=>record('error',{stage,message:String(reason?.message??reason),stack:reason?.stack||null});
 return {record,error,begin(name,detail){const id=++serial,start=now();active.set(id,{id,name,start,detail:clean(detail)});if(active.size>64)active.delete(active.keys().next().value);record('start',{id,name,...detail});let ended=false;return failure=>{if(ended)return;ended=true;active.delete(id);record('end',{id,name,ms:Math.round(now()-start),failed:!!failure});if(failure)error(failure,name);};},snapshot:()=>({entries:entries.slice(),active:[...active.values()]})};
}
