const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const result=await page.evaluate(async()=>{
  const module=await import('./js/combat-model-source.mjs');
  const clone=await module.loadCombatModel(new URL('./assets/models/weapons/low-poly-medieval/quiver.glb',document.baseURI));
  if('parser' in clone||'shadowPack' in clone)throw Error('Source graph leaked through clone');
  let disposed=0,vertices=0;clone.scene.traverse(o=>{if(o.geometry){vertices+=o.geometry.attributes.position.count;o.geometry.addEventListener('dispose',()=>disposed++);}for(const m of [o.material].flat().filter(Boolean)){m.addEventListener('dispose',()=>disposed++);for(const t of Object.values(m))if(t?.isTexture)t.addEventListener('dispose',()=>disposed++);}});
  const before=module.combatModelSourceCacheStats();module.clearUnusedCombatModelSources();const after=module.combatModelSourceCacheStats();
  if(after.entries||after.estimatedBytes||disposed||!vertices)throw Error('Source cleanup invalidated clone or retained cache');
  draw();return {before,after,cloneVertices:vertices,cloneDisposals:disposed};
 });await page.waitForTimeout(750);if(errors.length)throw Error(errors.join('\n'));console.log('PASS source-cache cleanup with active combat and live cloned equipment',JSON.stringify(result));
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
