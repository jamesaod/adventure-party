const fs=require('node:fs'),path=require('node:path');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 const session=await page.evaluate(()=>adventurePartyDiagnostics.snapshot().session);
 const file=path.join(process.env.DIAGNOSTICS_DIRECTORY,'checkpoints',session+'.json');
 let finished=false;
 const busy=page.evaluate(()=>{adventurePartyDiagnostics.checkpoint('TEST-before-block',{test:true});const end=performance.now()+3000;while(performance.now()<end){};adventurePartyDiagnostics.checkpoint('TEST-after-block',{test:true});}).then(()=>{finished=true;});
 const deadline=Date.now()+2500;let records=[];
 while(Date.now()<deadline){try{records=JSON.parse(fs.readFileSync(file,'utf8'));}catch{}if(records.some(r=>r.stage==='TEST-before-block'))break;await new Promise(r=>setTimeout(r,50));}
 if(finished||!records.some(r=>r.stage==='TEST-before-block'))throw Error('Checkpoint did not arrive during main-thread block');
 await busy;console.log('PASS checkpoint delivered to disk while game main thread was blocked');
 await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 console.log(await page.evaluate(()=>{const results=[];for(let x=0;x<=6;x++){game.player.x=x;game.player.y=0;const start=performance.now(),choice=chooseQuickCommandTarget(game.player);results.push({x,ms:Math.round(performance.now()-start),target:choice.target?.id,points:choice.path?.length});}return results;}));
 await page.waitForTimeout(500);records=JSON.parse(fs.readFileSync(file,'utf8'));if(!records.some(r=>r.stage==='path-complete')||!records.some(r=>r.stage==='quick-complete'))throw Error('Production checkpoints missing');console.log('PASS actual Quick selection and path checkpoints; '+session);
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
