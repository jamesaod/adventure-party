const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{const p=await browser.newPage({viewport:{width:1600,height:1000}});await p.goto('http://127.0.0.1:8276/');await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await p.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});console.log(JSON.stringify(await p.evaluate(async()=>{
 const {CombatWetBasins}=await import('./js/combat-wet-basins.mjs'),{clearUnitWaterline}=await import('./js/combat-corpse-waterline.mjs');
 const update=CombatWetBasins.prototype.update,sample=combatGpu.corpseWaterSample;let level=.04,calls=0,enabled=false;
 CombatWetBasins.prototype.update=function(...args){update.apply(this,args);this.water=level;};
 combatGpu.corpseWaterSample=(...args)=>{calls++;const w=sample(...args);if(enabled)return w;const {basinDepth,...old}=w;return old;};
 const result=[];try{AdventurePartyWeather.setAmount('rain',1);
 for(enabled of [false,true,false,true]){for(const u of allUnits())clearUnitWaterline(u);let models=0,frames=0,queries=0;
 for(let i=0;i<60;i++){level=.04+i*.0002;const before=adventurePartyCombatPerformance.frame,n=calls;draw();await new Promise(requestAnimationFrame);const s=adventurePartyCombatPerformance.snapshot();if(s.frame<=before)throw Error('No frame');if(i>=10){frames++;models+=s.cpuMs.modelTotal||0;queries+=calls-n;}}
 result.push({enabled,modelsMs:models/frames,terrainQueriesPerFrame:queries/frames,frames});}
 }finally{CombatWetBasins.prototype.update=update;combatGpu.corpseWaterSample=sample;}
 const errors=adventurePartyDiagnostics.snapshot().entries.filter(e=>e.type==='error');if(errors.length)throw Error(JSON.stringify(errors));return result;
 }),null,2));}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
