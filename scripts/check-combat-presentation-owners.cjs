const fs=require('node:fs');const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const b=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{const p=await b.newPage({viewport:{width:1900,height:1050}});const errors=[];p.on('pageerror',e=>errors.push(e.stack));p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('404'))errors.push(m.text().slice(0,1500));});await p.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
console.log('Preparation',await p.evaluate(async()=>{const t=performance.now();currentScreen='combat';combatScreen.classList.add('active');combatConditionsScreen.classList.remove('active');await startCombatSession({source:'combat-test',condition:'grass'});return {milliseconds:performance.now()-t,backend:combatGpu.diagnostics().backend};}));
const report=await p.evaluate(async()=>{
 const {directUnitFrame,sampleDirectPose}=await import('./js/combat-direct-units.mjs?v=outline-reuse2');
 const source=game.enemies.find(e=>directUnitFrame(directionalUnitPoseFrame(e)?.image))||game.player;
 const saved={allies:game.allies,enemies:game.enemies};
 const a={...source,id:'owner-check-a',x:game.player.x+1,y:game.player.y,alive:true,effects:[]};
 const b={...source,id:'owner-check-b',x:game.player.x+2,y:game.player.y,alive:true,effects:[]};
 try{
  game.enemies=[];game.allies=[a,b];
  for(let i=0;i<4;i++)await presentCombatFrame();
  const frameA=directUnitFrame(directionalUnitPoseFrame(a).image),frameB=directUnitFrame(directionalUnitPoseFrame(b).image);
  if(!frameA||!frameB)throw Error('Missing direct model');
  const die=unit=>Object.assign(unit,{alive:false,deathPresentationStartedAt:performance.now()-30000,deathAnimationDurationMs:1000,deathWorldOffset:{x:0,y:0},deathRotationDelta:0});
  die(a);for(let i=0;i<4;i++)await presentCombatFrame();
  const deadA=sampleDirectPose(frameA,a,undefined,performance.now(),100);
  const liveB=sampleDirectPose(frameB,b,undefined,performance.now(),100);
  if(!b.alive||deadA.asset===liveB.asset||deadA.asset.workshopPoseKey!=='settled')throw Error('First death did not isolate the corpse from the live actor');
  die(b);for(let i=0;i<4;i++)await presentCombatFrame();
  const deadB=sampleDirectPose(frameB,b,undefined,performance.now(),100);
  if(deadA.asset===deadB.asset||deadB.asset.workshopPoseKey!=='settled')throw Error('Two corpses share mutable state');
  return {type:source.type,firstDeathIsolated:true,independentCorpses:true};
 }finally{game.allies=saved.allies;game.enemies=saved.enemies;}
});console.log(JSON.stringify({report,errors},null,2));if(errors.length)throw Error('Actor owner exercise failed');
}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1;});

