const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const p=await browser.newPage(),errors=[];p.on('pageerror',e=>errors.push(e.message));await p.goto('http://127.0.0.1:8276/');await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 await p.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});draw();});
 const results=await p.evaluate(async()=>{
  const out=[],normalize=r=>JSON.stringify(r,(k,v)=>k==='target'||k==='nearest'?v?.id||null:v);
  for(const unit of [game.player,game.allies?.[0],...game.enemies.slice(0,2)].filter(Boolean)){
   const quick=isPlayerControlledUnit(unit),t=performance.now(),expected=quick?chooseQuickCommandTarget(unit):selectMobPartyTarget(unit),syncMs=performance.now()-t;
   const start=performance.now(),actual=await chooseCombatNavigationTarget(unit,{quick}),workerMs=performance.now()-start;
   if(!actual)throw Error('Plan cancelled: '+unit.name+' '+combatNavigationPlanner?.stats.error);
   for(const field of ['target','path'])if(normalize({[field]:expected[field]})!==normalize({[field]:actual[field]}))throw Error('Mismatch '+unit.name+' '+field+' '+normalize(expected)+' '+normalize(actual));
   out.push({unit:unit.name,controller:unit.controller,syncMs,workerMs,points:actual.path?.length});
   if(unit.controller==='mob'){
    const target=actual.target;if(target){const before=pathToClosestReachable(unit,target,unit,3),after=await pathToClosestReachableAsync(unit,target,unit,3);if(JSON.stringify(before)!==JSON.stringify(after))throw Error('Closest mismatch '+unit.name);}
   }
  }
  const archer=game.allies.find(u=>u.rangedWeapon);if(archer){const before=pathToNearestRangedFiringHex(archer),after=await pathToNearestRangedFiringHexAsync(archer);if(normalize(before)!==normalize(after))throw Error('Ranged plan mismatch');out.push({rangedCompared:true});}
  const npc={...game.enemies[0],controller:'npc'};const before=selectMobPartyTarget(npc),after=await chooseCombatNavigationTarget(npc);if(before.target!==after.target||JSON.stringify(before.path)!==JSON.stringify(after.path))throw Error('NPC policy mismatch');out.push({npcCompared:true});
  const unit=game.player,oldActive=game.active,job=searchRotatingFootprintPathAsync(unit,unit,{goal:()=>false,maxSteps:5});game.active='cancelled-test-turn';const cancelled=await job;game.active=oldActive;if(cancelled!==null)throw Error('Stale movement accepted');
  return {comparisons:out,cancelled:true,stats:{...combatNavigationPlanner.stats}};
 });
 if(errors.length)throw Error(errors.join(' | '));require('node:fs').writeFileSync('docs/navigation-planning-r494.json',JSON.stringify(results,null,2)+'\n');console.log(JSON.stringify(results,null,2));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
