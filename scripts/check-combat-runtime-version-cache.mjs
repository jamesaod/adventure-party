import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import http from 'node:http';
import {createRequire} from 'node:module';
import {writeRuntimeBuild} from './build-runtime-versions.mjs';
const require=createRequire(import.meta.url),{chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'ap-version-browser-')),requests=[];
const write=(file,data)=>{fs.mkdirSync(path.dirname(path.join(dir,file)),{recursive:true});fs.writeFileSync(path.join(dir,file),data);};
let browser,server;
try{
 write('index.html','<script type="importmap">{"imports":{}}</script><script type="module" src="js/main.mjs?v=old"></script>');
 write('js/main.mjs',"import * as first from './parent.mjs?v=old'; import * as second from './parent.mjs?v=older'; import {runtimeWorkerUrl} from './runtime-worker-url.mjs';const worker=new Worker(runtimeWorkerUrl('./task-worker.mjs',import.meta.url),{type:'module'});worker.onmessage=e=>{window.result={value:first.value,same:first===second,worker:e.data};worker.terminate();};");
 write('js/parent.mjs',"export {value} from './leaf.mjs';");write('js/leaf.mjs','export const value=1;');
 write('js/task-worker.mjs',"import {value} from './leaf.mjs';postMessage(value);");
 write('js/runtime-worker-url.mjs',fs.readFileSync(new URL('../js/runtime-worker-url.mjs',import.meta.url),'utf8'));
 const options={workerEntries:['js/task-worker.mjs']},first=writeRuntimeBuild(dir,options);
 server=http.createServer((req,res)=>{const url=new URL(req.url,'http://localhost'),file=url.pathname==='/'?'index.html':url.pathname.slice(1);const target=path.resolve(dir,file);if(!target.startsWith(path.resolve(dir)+path.sep)||!fs.existsSync(target)){res.writeHead(404);res.end();return;}if(/\.m?js$/.test(file))requests.push(req.url);res.writeHead(200,{'Content-Type':file.endsWith('.html')?'text/html':'text/javascript','Cache-Control':file.endsWith('.html')?'no-store':'public,max-age=31536000,immutable'});res.end(fs.readFileSync(target));});
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 browser=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));const base='http://127.0.0.1:'+server.address().port;
 async function load(n){await page.goto(base+'/?visit='+n);await page.waitForFunction(()=>window.result);return page.evaluate(()=>window.result);}
 assert.deepEqual(await load(1),{value:1,same:true,worker:1});const before=requests.length;
 assert.deepEqual(await load(2),{value:1,same:true,worker:1});const cachedRequests=requests.length-before;assert.equal(cachedRequests,0,'Unchanged build actually uses browser HTTP cache');
 write('js/leaf.mjs','export const value=2;');const second=writeRuntimeBuild(dir,options);assert.notEqual(first.version,second.version);
 const boundary=requests.length;assert.deepEqual(await load(3),{value:2,same:true,worker:2});assert(requests.slice(boundary).every(url=>url.includes('build='+second.version)),'New main and worker dependencies use only the new graph');assert.deepEqual(errors,[]);
 console.log('PASS warm immutable-cache update: deep leaf 1 -> 2, identical module aliases, worker leaf 1 -> 2; unchanged reload made '+cachedRequests+' JS requests');
}finally{await browser?.close();if(server)await new Promise(resolve=>server.close(resolve));const target=path.resolve(dir);if(!target.startsWith(path.resolve(os.tmpdir())+path.sep)||!path.basename(target).startsWith('ap-version-browser-'))throw Error('Unsafe cleanup');fs.rmSync(target,{recursive:true,force:true});}
