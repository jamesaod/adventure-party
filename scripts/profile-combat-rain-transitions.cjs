const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{const p=await browser.newPage({viewport:{width:1600,height:1000}});await p.goto('http://127.0.0.1:8276/');await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await p.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});console.log(JSON.stringify(await p.evaluate(async()=>{
 const {CombatPuddleEffects}=await import('./js/combat-puddle-effects.mjs'),begin=CombatPuddleEffects.prototype.begin,rainDraw=drawRainWeather;let suppress=false;
 CombatPuddleEffects.prototype.begin=function(...args){const result=begin.apply(this,args);if(suppress)this.rings.length=0;return result;};
 const {CombatWetBasins}=await import('./js/combat-wet-basins.mjs'),step=CombatWetBasins.prototype.step,waterSample=combatGpu.corpseWaterSample;let freezeWater=false;CombatWetBasins.prototype.step=function(...args){if(!freezeWater)return step.apply(this,args);}; const results=[],slowFrames=[],slowGL=[],restoreGL=[];
 for(const name of ['compileShader','linkProgram','getProgramParameter','getShaderParameter','drawElements','drawArrays','texImage2D','texSubImage2D','clear']){
  const proto=WebGL2RenderingContext.prototype,fn=proto[name];if(!fn)continue;
  proto[name]=function(...args){const at=performance.now();try{return fn.apply(this,args);}finally{const ms=performance.now()-at;if(ms>15)slowGL.push({name,at,ms,stack:new Error().stack});}};restoreGL.push(()=>proto[name]=fn);
 }
 const resultsStart=performance.now();const resultsDummy=0;try{for(const phase of ['clear','rain-start','rain-steady','no-streaks','no-ripples','rain-restored','no-waterlines','fixed-waterlevel','rain-water-restored']){
  if(phase==='rain-start')AdventurePartyWeather.setAmount('rain',1);
  combatGpu.corpseWaterSample=phase==='no-waterlines'?null:waterSample;freezeWater=phase==='fixed-waterlevel';drawRainWeather=phase==='no-streaks'?()=>{}:rainDraw;suppress=phase==='no-ripples';
  const end=performance.now()+(phase==='rain-start'?10000:5000),sum={},samples=[];let prior=adventurePartyCombatPerformance.frame;
  while(performance.now()<end){draw();await new Promise(requestAnimationFrame);const s=adventurePartyCombatPerformance.snapshot();if(s.frame===prior)continue;prior=s.frame;samples.push(s.cpuMs.frameSubmission);if(s.cpuMs.frameSubmission>40)slowFrames.push({phase,at:performance.now()-resultsStart,absoluteAt:performance.now(),cpu:s.cpuMs,counters:s.counters,wet:combatGpu.wetGroundState()});for(const [k,v] of Object.entries(s.cpuMs))sum[k]=(sum[k]||0)+v;}
  samples.sort((a,b)=>a-b);results.push({phase,frames:samples.length,median:samples[Math.floor(samples.length/2)],max:samples.at(-1),cpu:Object.fromEntries(Object.entries(sum).filter(([k])=>['frameSubmission','modelTotal','gpuSetup','waterEffects','weatherVfx','unitShadows'].includes(k)).map(([k,v])=>[k,v/samples.length])),wet:combatGpu.wetGroundState(),puddles:combatGpu.puddleEffectsState()});
 }
 }finally{for(const restore of restoreGL)restore();combatGpu.corpseWaterSample=waterSample;CombatWetBasins.prototype.step=step;drawRainWeather=rainDraw;CombatPuddleEffects.prototype.begin=begin;}return {results,slowFrames,slowGL};
}),null,2));}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});

