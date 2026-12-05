// Local bridge to the original, still-browser-based creator and physics tools.
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import {randomUUID} from 'node:crypto';
const [rootArg,stateFile]=process.argv.slice(2),root=await fs.realpath(rootArg),token=randomUUID();
const tuningFile=path.join(path.dirname(stateFile),'flail-lab-tuning.json');
let expires=Date.now()+30*60*1000;
const types={'.html':'text/html','.js':'text/javascript','.mjs':'text/javascript','.json':'application/json','.css':'text/css','.png':'image/png','.jpg':'image/jpeg','.webp':'image/webp','.svg':'image/svg+xml','.glb':'model/gltf-binary','.woff2':'font/woff2'};
const server=http.createServer(async(req,res)=>{
 try{
  expires=Date.now()+30*60*1000;
  const url=new URL(req.url,'http://127.0.0.1');
  if(url.pathname==='/__workshop_health'){res.setHeader('Content-Type','application/json');res.end(JSON.stringify({token,root}));return;}
  if(url.pathname==='/__flail_tuning'){
   if(req.method!=='POST'||req.headers['x-workshop-token']!==token){res.writeHead(403);res.end();return;}
   let body='';for await(const chunk of req){body+=chunk;if(body.length>4096)throw Error('Request too large');}
   const {normalizeFlailTuning}=await import('../js/flail-tuning.mjs');
   await fs.writeFile(tuningFile,JSON.stringify(normalizeFlailTuning(JSON.parse(body))));res.end('ok');return;
  }
  if(!['GET','HEAD'].includes(req.method)){res.writeHead(405);res.end();return;}
  const relative=decodeURIComponent(url.pathname).replace(/^\/+/,''),segments=relative.split(/[\\/]/);
  if(segments.some(s=>s.startsWith('.'))){res.writeHead(403);res.end();return;}
  const file=await fs.realpath(path.resolve(root,relative||'mob-workshop.html'));
  if(!file.startsWith(root+path.sep)){res.writeHead(403);res.end();return;}
  let data=await fs.readFile(file);
  if(relative==='flail-test.html')data=Buffer.from(data.toString()+`<script>localStorage.setItem('adventure-party.flail-tuning.v1',${JSON.stringify(await fs.readFile(tuningFile,'utf8').catch(()=>'{}'))});let previous='';setInterval(()=>{const value=localStorage.getItem('adventure-party.flail-tuning.v1')||'{}';if(value!==previous){previous=value;fetch('/__flail_tuning',{method:'POST',headers:{'x-workshop-token':${JSON.stringify(token)}},body:value}).catch(()=>{});}},500);</script>`);
  res.setHeader('Content-Type',types[path.extname(file)]||'application/octet-stream');res.setHeader('Cache-Control','no-store');res.end(req.method==='HEAD'?undefined:data);
 }catch(error){res.writeHead(error.code==='ENOENT'?404:400);res.end('Local tool resource unavailable');}
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
await fs.mkdir(path.dirname(stateFile),{recursive:true});
await fs.writeFile(stateFile,JSON.stringify({url:'http://127.0.0.1:'+server.address().port,token,root,pid:process.pid}));
setInterval(()=>{if(Date.now()>expires)server.close(()=>process.exit(0));},10000).unref();
