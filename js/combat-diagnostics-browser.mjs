import {createDiagnosticLog} from './combat-diagnostic-log.mjs';
const log=createDiagnosticLog(),key='adventure-party-diagnostics-v1',session=Date.now()+'-'+Math.random().toString(36).slice(2,8);
let previous=null,context=()=>({}),busy=false,lastSend=-Infinity,storageStatus='available',receiverStatus='connecting';
try{previous=JSON.parse(localStorage.getItem(key)||'null');}catch{storageStatus='unavailable';}
const metadata={session,startedAt:new Date().toISOString(),browser:navigator.userAgent,logicalProcessors:navigator.hardwareConcurrency,build:JSON.parse(document.getElementById('buildMetadata')?.textContent||'{}')};
const snapshot=()=>{let state={};try{state=context();}catch{}return {...metadata,...log.snapshot(),context:state};};
const local=['127.0.0.1','localhost','[::1]'].includes(location.hostname);
async function send(force=false){if(!local||busy||(!force&&performance.now()-lastSend<500))return;busy=true;lastSend=performance.now();const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),1500);try{const response=await fetch('http://127.0.0.1:8277/diagnostics',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(snapshot()),signal:controller.signal});receiverStatus=response.ok?'connected':'unavailable';}catch{receiverStatus='unavailable';}finally{clearTimeout(timer);busy=false;}}
function save(){try{localStorage.setItem(key,JSON.stringify(snapshot()));}catch{storageStatus='unavailable';}void send();}
let checkpointSequence=0;
function checkpoint(stage,detail={}){
 if(!local)return;
 try{
  const body=JSON.stringify({session,sequence:++checkpointSequence,at:Math.round(performance.now()),build:metadata.build.localBuild,stage,detail});
  if(body.length>8192)return;
  navigator.sendBeacon('http://127.0.0.1:8277/checkpoint',new Blob([body],{type:'text/plain'}));
 }catch{}
}
const api={checkpoint,begin(name,detail={}){try{const end=log.begin(name,detail);void send();return end;}catch{return ()=>{};}},record:(...args)=>log.record(...args),error:(...args)=>{log.error(...args);save();},setContext:fn=>context=fn,snapshot,previous:()=>previous,export(){const blob=new Blob([JSON.stringify({current:snapshot(),previous},null,2)],{type:'application/json'}),url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='adventure-party-diagnostics-'+session+'.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);},status:()=>({receiver:receiverStatus,storage:storageStatus})};
globalThis.adventurePartyDiagnostics=api;
addEventListener('error',event=>api.error(event.error||event.message,'uncaught'));
addEventListener('unhandledrejection',event=>api.error(event.reason,'promise'));
for(const type of ['webglcontextlost','webglcontextrestored'])document.addEventListener(type,()=>{log.record(type);save();},true);
document.addEventListener('adventure-party:unit-render-progress',event=>log.record('preparation-progress',{message:String(event.detail?.step||event.detail?.message||'progress')}));
let last=performance.now();setInterval(()=>{const now=performance.now(),gap=now-last;last=now;if(!document.hidden&&gap>7000)log.record('event-loop-delay',{ms:Math.round(gap-5000),note:'Elapsed delay; not proof of CPU work'});save();const label=document.getElementById('diagnosticStatus');if(label)label.textContent='Diagnostics: '+receiverStatus+' · recovery '+storageStatus;},5000);
addEventListener('pagehide',save);document.addEventListener('visibilitychange',()=>{last=performance.now();if(document.hidden)save();});
document.addEventListener('click',event=>{if(event.target.closest?.('[data-export-diagnostics]'))api.export();});
log.record('session-start');save();
