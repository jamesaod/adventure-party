const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const result=await page.evaluate(async(moving)=>{
 const T=await import('./assets/vendor/three/three.module.min.js'),perf=adventurePartyCombatPerformance,api=adventurePartyDirectUnits;
 const originals=[],rows={},stack=[];let scope='frame',enabled=false,renderer,gpu,actor;
 const record=(name,ms)=>{if(!enabled)return;const r=rows[name]||(rows[name]={calls:0,totalMs:0,maxMs:0});r.calls++;r.totalMs+=ms;r.maxMs=Math.max(r.maxMs,ms);};
 const timed=(key,fn)=>{const t=performance.now();try{return fn();}finally{record(key,performance.now()-t);}};
 const patch=(o,k,make)=>{const old=o[k];o[k]=make(old);originals.push(()=>o[k]=old);};
 const within=(s,fn)=>{const old=scope;scope=s;try{return timed(s,fn);}finally{scope=old;}};
 const hook=T.Mesh.prototype.onBeforeRender;T.Mesh.prototype.onBeforeRender=function(r,...args){renderer=r;return hook.call(this,r,...args);};
 try{await presentCombatFrame();}finally{T.Mesh.prototype.onBeforeRender=hook;}
 if(!renderer)throw Error('Renderer not captured');
 patch(perf,'measure',old=>function(name,fn){stack.push(name);try{return timed('phase:'+name,()=>old.call(this,name,fn));}finally{stack.pop();}});
 for(const name of ['render','setRenderTarget','clear'])patch(renderer,name,old=>function(...args){return timed(scope+' / '+(stack.at(-1)||'unlabelled')+' / renderer.'+name,()=>old.apply(this,args));});
 const gl=renderer.getContext();for(const name of ['bufferData','bufferSubData','texImage2D','texSubImage2D','texStorage2D','renderbufferStorageMultisample','blitFramebuffer'])patch(gl,name,old=>function(...args){return timed(scope+' / '+(stack.at(-1)||'unlabelled')+' / gl.'+name,()=>old.apply(this,args));});
 patch(api,'draw',old=>function(g,image,options){gpu=g;const selected=options.entity?.repositoryMobId==='wood-elf-archer';if(!selected)return old.apply(this,arguments);actor=options.entity;const unit=g.unitScene;g.unitScene=function(cb,...rest){return unit.call(this,(...args)=>within('archer body callback',()=>cb(...args)),...rest);};try{return within('archer queue',()=>old.call(this,g,image,options));}finally{g.unitScene=unit;}});
 for(const name of ['liveShadow','gpuOutline'])patch(api,name,old=>function(...args){const e=args[name==='liveShadow'?1:2];return e?.repositoryMobId==='wood-elf-archer'?within('archer '+name,()=>old.apply(this,args)):old.apply(this,args);});
 try{
  for(let i=0;i<20;i++)await presentCombatFrame();
  const priorWalk=actor?.walkPresentation,before=perf.frame;enabled=true;try{for(let i=0;i<80;i++){if(moving&&actor)actor.walkPresentation={from:{x:actor.x,y:actor.y},to:{x:actor.x,y:actor.y},t:0,heading:actor.facing,yawOffset:0,...priorWalk,seconds:i/60};await presentCombatFrame();}}finally{enabled=false;if(actor)actor.walkPresentation=priorWalk;}
  const frames=perf.frame-before;return {build:'R238C496',browser:navigator.userAgent,scenario:moving?'One production archer walking in place; remaining roster standing':'Normal production grass battlefield, standing roster, no visual omissions',frames,archerCaptured:!!actor,rows:Object.fromEntries(Object.entries(rows).map(([k,v])=>[k,{...v,msPerFrame:v.totalMs/frames}])),gpuDiagnostics:gpu?.diagnostics(),profile:perf.snapshot(),limitations:'Instrumented CPU elapsed time includes nested calls and browser/driver stalls, not GPU execution time. Renderer-wide phases include other units; only archer-labelled scopes are attributed to the pilot appearance.'};
 }finally{for(const restore of originals.reverse())restore();}
 },process.argv.includes('--moving'));require('node:fs').writeFileSync(process.argv.includes('--moving')?'docs/unit-production-passes-moving-r496.json':'docs/unit-production-passes-r496.json',JSON.stringify(result,null,2)+'\n');console.log(JSON.stringify({frames:result.frames,archer:result.archerCaptured,rows:Object.fromEntries(Object.entries(result.rows).filter(([k,v])=>k.startsWith('archer')||k.startsWith('phase:')&&['modelTotal','unitSubmission','hiddenOutlines','shadowDraw','unitShadows','composite'].some(n=>k.endsWith(n)))) ,targets:result.gpuDiagnostics?.targetPool},null,2));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
