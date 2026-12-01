const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const p=await browser.newPage(),errors=[];p.on('pageerror',e=>errors.push(e.message));await p.goto('http://127.0.0.1:8276/');await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 const report=await p.evaluate(async()=>{
 const T=await import('./assets/vendor/three/three.module.min.js'),original=T.Mesh.prototype.onBeforeRender;let renderer;
 T.Mesh.prototype.onBeforeRender=function(...args){renderer=args[0];return original.apply(this,args);};
 try{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});for(let i=0;i<3;i++){draw();await new Promise(requestAnimationFrame);}
 const {snapshotWorkshopTextureUsage}=await import('./js/combat-live-memory.mjs');if(!renderer)throw Error('No active WebGL renderer captured');return snapshotWorkshopTextureUsage(renderer);
 }finally{T.Mesh.prototype.onBeforeRender=original;}
 });if(errors.length)throw Error(errors.join(' | '));require('node:fs').writeFileSync('docs/workshop-texture-audit-r491.json',JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify(report));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
