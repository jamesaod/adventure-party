import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import {request} from './native-workshop-rpc.mjs';
const library=await fs.mkdtemp(path.join(os.tmpdir(),'workshop-tools-'));
let state;
try{
 for(const page of ['character-creator.html','synty-workshop.html','flail-test.html']){
  const result=await request({op:'open-tool',library,page,tuning:{length:.7,mass:2.1}});
  const response=await fetch(result.url);assert.equal(response.status,200);assert((await response.text()).includes('<html'));
 }
 state=JSON.parse(await fs.readFile(path.join(library,'browser-tools.json'),'utf8'));
 assert.equal((await fetch(state.url+'/.git/config')).status,403);
 assert.equal((await fetch(state.url+'/__flail_tuning',{method:'POST',body:'{}'})).status,403);
 assert.equal((await fetch(state.url+'/__flail_tuning',{method:'POST',headers:{'x-workshop-token':state.token},body:JSON.stringify({length:.8,mass:3})})).status,200);
 assert.deepEqual((await request({op:'flail-lab-settings',library})).tuning,{length:.8,mass:3});
 console.log('PASS original creator/lab routes, local-only tuning transfer and restricted filesystem paths');
}finally{if(!state)state=JSON.parse(await fs.readFile(path.join(library,'browser-tools.json'),'utf8'));process.kill(state.pid);}
