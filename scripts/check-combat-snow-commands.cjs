const fs=require('node:fs');const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const b=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{const p=await b.newPage({viewport:{width:1900,height:1050}});const errors=[];p.on('pageerror',e=>errors.push(e.stack));p.on('console',m=>{if(m.type()==='error'&&!m.text().includes('404'))errors.push(m.text().slice(0,1500));});await p.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
console.log('Preparation',await p.evaluate(async()=>{const t=performance.now();currentScreen='combat';combatScreen.classList.add('active');combatConditionsScreen.classList.remove('active');await startCombatSession({source:'combat-test',condition:'grass'});return {milliseconds:performance.now()-t,backend:combatGpu.diagnostics().backend};}));
const report=await p.evaluate(async()=>{
 const state=globalThis.adventurePartySnow;state.intensity=0;state.paused=true;
 const click=id=>{const button=document.getElementById(id);if(!button)throw Error('Missing '+id);button.click();};
 click('snowClear');await presentCombatFrame();const baseline=combatGpu.snowCoatCoverage();
 click('snowMore');click('snowClear');click('snowMore');
 const issued=state.commandJournal.next;await presentCombatFrame();
 const added=combatGpu.snowCoatCoverage();
 if(state.commandJournal.acknowledged!==issued||state.commandJournal.pending.length)throw Error('Snow commands not acknowledged');
 if(!(added.first>baseline.first))throw Error('Add after clear was lost');
 const {enqueueSnowCommand}=await import('./js/combat-snow-commands.mjs');enqueueSnowCommand(state,'fill');await presentCombatFrame();
 const filled=combatGpu.snowCoatCoverage();if(!(filled.first>0))throw Error('Fill did not apply');
 click('snowClear');await presentCombatFrame();const cleared=combatGpu.snowCoatCoverage();
 if(cleared.first!==baseline.first||cleared.second!==baseline.second||cleared.depth!==baseline.depth)throw Error('Clear did not restore baseline: '+JSON.stringify({baseline,cleared}));
 if(state.commandJournal.pending.length)throw Error('Unacknowledged commands after clear');
 return {issued:state.commandJournal.next,acknowledged:state.commandJournal.acknowledged,baseline,added,filled,cleared};
});console.log(JSON.stringify({report,errors},null,2));if(errors.length)throw Error('Snow command scene check failed');
}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1;});



