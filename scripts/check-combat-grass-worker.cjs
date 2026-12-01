const fs=require('node:fs');const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const b=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{const p=await b.newPage({viewport:{width:1900,height:1050}});const errors=[];p.on('pageerror',e=>errors.push(e.stack));p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('404'))errors.push(m.text().slice(0,1500));});await p.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
console.log('Preparation',await p.evaluate(async()=>{const t=performance.now();currentScreen='combat';combatScreen.classList.add('active');combatConditionsScreen.classList.remove('active');await startCombatSession({source:'combat-test',condition:'grass'});return {milliseconds:performance.now()-t,backend:combatGpu.diagnostics().backend};}));

const result=await p.evaluate(async()=>{
 const samples=[];for(let n=0;n<4;n++){
  camera.x+=n?2:0;
  for(let i=0;i<60;i++){await presentCombatFrame();await new Promise(r=>setTimeout(r,10));}
  samples.push({worker:adventurePartyCombatPerformance.snapshot().execution.workers.find(s=>s.name==='Grass preparation'),counters:adventurePartyCombatPerformance.snapshot().counters});
 }
 const worker=samples.at(-1).worker;if(!worker||!worker.jobs||worker.error)throw Error('Grass worker did not prepare placements: '+JSON.stringify(worker));return samples;
});console.log(JSON.stringify({result,errors},null,2));if(errors.length)throw Error('Grass worker scene errors');
}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1;});