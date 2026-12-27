// Single outstanding request per editor, with the same module for browser tests.
import {groundFloor} from './house-ground.mjs';
let tail=Promise.resolve();
const recent=new Map();
export function generate(bays){
 const host=globalThis.chrome?.webview;
 if(!host)return Promise.resolve(groundFloor(bays));
 const key=JSON.stringify(bays);
 if(recent.has(key))return recent.get(key);
 const task=tail.then(()=>new Promise((resolve,reject)=>{
  const id=crypto.randomUUID(),prefix='ground:'+id+':';
  function finish(){clearTimeout(timer);host.removeEventListener('message',receive)}
  function receive({data}){
   if(typeof data!=='string'||!data.startsWith(prefix))return;
   finish();
   try{
    const result=JSON.parse(data.slice(prefix.length));
    if(!Array.isArray(result)||result.length!==bays.length)throw Error('Ground floor generation failed');
    resolve(result);
   }catch(e){reject(e)}
  }
  const timer=setTimeout(()=>{finish();reject(Error('GodotJS ground floor timed out'))},12000);
  host.addEventListener('message',receive);
  host.postMessage(prefix+key);
 }));
 recent.set(key,task);
 if(recent.size>32)recent.delete(recent.keys().next().value);
 tail=task.catch(()=>recent.delete(key));
 return task;
}
