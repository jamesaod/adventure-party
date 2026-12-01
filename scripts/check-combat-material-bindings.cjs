const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const result=await page.evaluate(async()=>{
  const {directUnitFrame}=await import('./js/combat-direct-units.mjs'),api=adventurePartyDirectUnits,old=api.draw,prior=globalThis.adventurePartyDeduplicateMaterialBindings;
  const before=new Map(),after=new Map();let phase=null,visits,unique,pilot=false;
  api.draw=function(g,image,options){const frame=directUnitFrame(image);if(options.entity?.repositoryMobId!=='wood-elf-archer')return old.apply(this,arguments);
   pilot=frame.asset.deduplicateMaterialBindings===true;const mats=[];frame.asset.group.traverse(o=>{if(o.isMesh)mats.push(...[o.material].flat());});visits=mats.length;unique=new Set(mats).size;
   const original=g.unitScene;g.unitScene=function(cb,...rest){return original.call(this,(renderer,view)=>{const result=cb(renderer,view);if(phase){const target=renderer.getRenderTarget(),data=new Uint8Array(target.width*target.height*4);renderer.readRenderTargetPixels(target,0,0,target.width,target.height,data);(phase==='before'?before:after).set(options.entity.id,{width:target.width,height:target.height,data});}return result;},...rest);};
   try{return old.call(this,g,image,options);}finally{g.unitScene=original;}
  };
  try{
   for(let i=0;i<15;i++)await presentCombatFrame();globalThis.adventurePartyDeduplicateMaterialBindings=false;phase='before';await presentCombatFrame();
   globalThis.adventurePartyDeduplicateMaterialBindings=true;phase='after';await presentCombatFrame();phase=null;
   if(!pilot||!before.size||before.size!==after.size)throw Error('Missing production pilot');let pixels=0,nonblank=0;
   for(const [id,a] of before){const b=after.get(id);if(!b||a.width!==b.width||a.height!==b.height)throw Error('Target dimensions changed');for(let i=0;i<a.data.length;i++){if(a.data[i]!==b.data[i])throw Error('Production pixel mismatch for '+id+' at '+i);if(i%4===3&&a.data[i])nonblank++;}pixels+=a.width*a.height;}
   if(!nonblank)throw Error('Blank fixture');return {archers:before.size,pixelsCompared:pixels,differingChannels:0,materialVisitsBefore:visits,materialBindingsAfter:unique};
  }finally{api.draw=old;globalThis.adventurePartyDeduplicateMaterialBindings=prior;}
 });require('node:fs').writeFileSync('docs/unit-material-parity-r496.json',JSON.stringify(result,null,2)+'\n');console.log(result);
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
