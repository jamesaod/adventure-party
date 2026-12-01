const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const p=await browser.newPage(),errors=[];p.on('pageerror',e=>errors.push(e.message));if(process.env.BODY_ARRAY_SHARING==='false')await p.addInitScript(()=>{globalThis.adventurePartyShareBodyArrays=false;});await p.goto('http://127.0.0.1:8276/');await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 await p.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});draw();});
 const report=await p.evaluate(()=>adventurePartyDirectUnits.memorySnapshot());
 if(errors.length)throw Error(errors.join(' | '));
 require('node:fs').writeFileSync(process.argv[2]||'docs/live-memory-r488.json',JSON.stringify(report,null,2)+'\n');
 console.log(JSON.stringify(report,null,2));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
