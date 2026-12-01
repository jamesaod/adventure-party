const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});draw();});
 const results=await page.evaluate(async()=>{
  const {CombatPuddleEffects}=await import('./js/combat-puddle-effects.mjs'),{createPuddleParticleBuffers,preparePuddleParticles,puddleEligibility,preparePuddleRings}=await import('./js/combat-puddle-preparation.mjs');
  const worker=new Worker('./scripts/fixtures/puddle-preparation-worker.mjs',{type:'module'});
  try{
   await new Promise((resolve,reject)=>{const timer=setTimeout(()=>reject(Error('Worker startup timeout')),10000);worker.onmessage=e=>{if(e.data.ready){clearTimeout(timer);resolve();}};worker.onerror=e=>{clearTimeout(timer);reject(Error(e.message));};});
   const face={grass:true,snowEligible:1,grassUnit:128/3,grassSquash:.568329,points:[{x:-2000,y:-2000},{x:2000,y:-2000},{x:2000,y:2000},{x:-2000,y:2000}]},fx=new CombatPuddleEffects({water:()=>.12,elevation:()=>-.1524,waterAt:(x,y)=>{const s=combatGpu.streamSample(x,y);return s.depth>.001?s:null;}});
   fx.collect([face]);for(let i=0;i<5;i++)fx.impact(0,0);for(const p of fx.particles)p.age=.2;
   const output=createPuddleParticleBuffers(),rings=new Float32Array(96*4);let calls=0;const sample=fx.sampleFace.bind(fx);fx.sampleFace=(...a)=>{calls++;return sample(...a);};
   const expectedCount=preparePuddleParticles(fx.particles,puddleEligibility(fx),output);preparePuddleRings(fx.rings,rings);
   const measure=fn=>{for(let i=0;i<50;i++)fn();const t=performance.now();for(let i=0;i<500;i++)fn();return (performance.now()-t)/500;};
   const originalMainMs=measure(()=>{preparePuddleParticles(fx.particles,p=>!!fx.sampleFace(p.face,p.x,p.y),output);preparePuddleRings(fx.rings,rings);});
   const optimizedMainMs=measure(()=>{preparePuddleParticles(fx.particles,puddleEligibility(fx),output);preparePuddleRings(fx.rings,rings);});
   calls=0;preparePuddleParticles(fx.particles,puddleEligibility(fx),output);const uniqueChecks=calls;
   const samples=[];
   for(let id=0;id<30;id++){
    const start=performance.now(),eligible=puddleEligibility(fx),particles=fx.particles.map(p=>{const {face,...plain}=p;return {...plain,eligible:eligible(p)};}),plainRings=fx.rings.map(p=>{const {face,...plain}=p;return plain;}),captureMs=performance.now()-start;
    let submitMs=0;const result=await new Promise((resolve,reject)=>{const timer=setTimeout(()=>reject(Error('Worker job timeout')),5000);worker.onmessage=e=>{if(e.data.id===id){clearTimeout(timer);resolve(e.data);}};const t=performance.now();worker.postMessage({id,particles,rings:plainRings});submitMs=performance.now()-t;});
    const roundTripMs=performance.now()-start;if(result.error)throw Error(result.error);if(result.count!==expectedCount)throw Error('Worker count differs');
    for(const key of Object.keys(output))for(let i=0;i<result.count*(key==='positions'?3:1);i++)if(result[key][i]!==output[key][i])throw Error('Worker changed '+key);
    for(let i=0;i<rings.length;i++)if(result.rings[i]!==rings[i])throw Error('Worker changed rings');
    const t=performance.now();for(const key of Object.keys(output))output[key].set(result[key]);rings.set(result.rings);const applyMs=performance.now()-t;
    samples.push({captureMs,submitMs,applyMs,computeMs:result.computeMs,roundTripMs});
   }
   const average=key=>samples.reduce((s,v)=>s+v[key],0)/samples.length;
   const burstParticles=fx.particles;fx.particles=Array.from({length:104},(_,i)=>({...burstParticles[i%burstParticles.length],x:(Math.floor(i/2)%10)*30,y:Math.floor(i/20)*30,age:.15}));
   const normalRain={particles:fx.particles.length,originalMainMs:measure(()=>preparePuddleParticles(fx.particles,p=>!!fx.sampleFace(p.face,p.x,p.y),output)),optimizedMainMs:measure(()=>preparePuddleParticles(fx.particles,puddleEligibility(fx),output))};fx.particles=burstParticles;
   const liveContacts={calls:0,totalMs:0,maxMs:0,maxMovers:0},liveRain={calls:0,totalMs:0,maxMs:0};
   const walk=CombatPuddleEffects.prototype.walk,begin=CombatPuddleEffects.prototype.begin;
   CombatPuddleEffects.prototype.walk=function(movers){const t=performance.now();try{return walk.call(this,movers);}finally{const ms=performance.now()-t;liveContacts.calls++;liveContacts.totalMs+=ms;liveContacts.maxMs=Math.max(liveContacts.maxMs,ms);liveContacts.maxMovers=Math.max(liveContacts.maxMovers,movers.length);}};
   CombatPuddleEffects.prototype.begin=function(...args){const t=performance.now();try{return begin.apply(this,args);}finally{const ms=performance.now()-t;liveRain.calls++;liveRain.totalMs+=ms;liveRain.maxMs=Math.max(liveRain.maxMs,ms);}};
   try{AdventurePartyWeather.setAmount('rain',1);for(let i=0;i<60;i++)await presentCombatFrame();AdventurePartyWeather.setAmount('rain',0);for(let i=0;i<10;i++)await presentCombatFrame();}finally{CombatPuddleEffects.prototype.walk=walk;CombatPuddleEffects.prototype.begin=begin;}
   if(!liveContacts.calls||!liveRain.calls)throw Error('Live rain instrumentation did not run');
   liveContacts.averageMs=liveContacts.totalMs/liveContacts.calls;liveRain.averageMs=liveRain.totalMs/liveRain.calls;

   return {particles:fx.particles.length,rings:fx.rings.length,uniqueChecks,originalMainMs,optimizedMainMs,worker:{captureMs:average('captureMs'),submitMs:average('submitMs'),applyMs:average('applyMs'),computeMs:average('computeMs'),roundTripMs:average('roundTripMs'),mainMs:average('captureMs')+average('submitMs')+average('applyMs')},exactWorkerComparisons:samples.length,rainToggleFrames:70,liveContacts,liveRain,normalRain};
  }finally{worker.terminate();}
 });
 if(errors.length)throw Error(errors.join(' | '));require('node:fs').writeFileSync('docs/puddle-worker-r495.json',JSON.stringify(results,null,2)+'\n');console.log(JSON.stringify(results,null,2));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
