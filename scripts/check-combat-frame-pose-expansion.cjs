const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await page.evaluate(async(mage)=>{if(mage){combatMobRoster[1].type='mob:wood-elf-mage';combatMobRoster[1].count=2;updateCombatMobSelection();}currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});},process.argv.includes('--mage'));
 const result=await page.evaluate(async()=>{
  const {directUnitFrame}=await import('./js/combat-direct-units.mjs'),api=adventurePartyDirectUnits,old=api.draw,prior=globalThis.adventurePartyFramePosePilot;
  const types=new Set(),before=new Map(),after=new Map(),watched=new Set(),restoreSamples=[],samples={before:0,after:0};let phase=null,visits,unique,pilot=false,sequence=0;
  api.draw=function(g,image,options){const frame=directUnitFrame(image);if(!frame?.asset.framePosePilot||!frame.asset.preparedPoseSafe)return old.apply(this,arguments);
   types.add(options.entity.repositoryMobId);pilot=frame.asset.framePosePilot===true;if(!watched.has(frame.asset)){watched.add(frame.asset);const sample=frame.asset.workshopSample;frame.asset.workshopSample=function(...args){if(phase)samples[phase]++;return sample.apply(this,args);};restoreSamples.push(()=>frame.asset.workshopSample=sample);} if(!options.entity.walkPresentation)options.entity.walkPresentation={from:{x:options.entity.x,y:options.entity.y},to:{x:options.entity.x,y:options.entity.y},t:0,seconds:(++sequence)*.07,yawOffset:0};const mats=[];frame.asset.group.traverse(o=>{if(o.isMesh)mats.push(...[o.material].flat());});visits=mats.length;unique=new Set(mats).size;
   const original=g.unitScene;g.unitScene=function(cb,...rest){return original.call(this,(renderer,view)=>{const result=cb(renderer,view);if(phase){const target=renderer.getRenderTarget(),data=new Uint8Array(target.width*target.height*4);renderer.readRenderTargetPixels(target,0,0,target.width,target.height,data);(phase==='before'?before:after).set(options.entity.id,{width:target.width,height:target.height,data});}return result;},...rest);};
   try{return old.call(this,g,image,options);}finally{g.unitScene=original;}
  };
  const oldShadow=api.liveShadow,oldOutline=api.gpuOutline,shadowBefore=new Map(),shadowAfter=new Map();
  api.liveShadow=function(image,entity,...rest){const result=oldShadow.call(this,image,entity,...rest);if(phase&&directUnitFrame(image)?.asset.framePosePilot&&directUnitFrame(image)?.asset.preparedPoseSafe){
   const data=JSON.stringify(result.parts.map(p=>[p.geometry.uuid,p.matrix.toArray(),p.bones?[...p.bones]:null,p.bind?.toArray(),p.unbind?.toArray(),p.groups]));
   (phase==='before'?shadowBefore:shadowAfter).set(entity.id,data);
  }return result;};
  api.gpuOutline=function(g,image,entity,options){if(!directUnitFrame(image)?.asset.framePosePilot||!directUnitFrame(image)?.asset.preparedPoseSafe)return oldOutline.apply(this,arguments);const original=g.unitOutline;
   g.unitOutline=function(cb,opts){return original.call(this,renderer=>{const result=cb(renderer);if(phase){const target=renderer.getRenderTarget(),data=new Uint8Array(target.width*target.height*4);renderer.readRenderTargetPixels(target,0,0,target.width,target.height,data);(phase==='before'?before:after).set('outline:'+entity.id,{width:target.width,height:target.height,data});}return result;},opts);};
   try{return oldOutline.call(this,g,image,entity,options);}finally{g.unitOutline=original;}
  };
  try{
   for(let i=0;i<15;i++)await presentCombatFrame();globalThis.adventurePartyFramePosePilot=false;phase='before';await presentCombatFrame();
   globalThis.adventurePartyFramePosePilot=true;phase='after';await presentCombatFrame();phase=null;
   if(!pilot||!before.size||before.size!==after.size)throw Error('Missing production pilot');let pixels=0,nonblank=0;
   for(const [id,a] of before){const b=after.get(id);if(!b||a.width!==b.width||a.height!==b.height)throw Error('Target dimensions changed');for(let i=0;i<a.data.length;i++){if(a.data[i]!==b.data[i])throw Error('Production pixel mismatch for '+id+' at '+i);if(i%4===3&&a.data[i])nonblank++;}pixels+=a.width*a.height;}
   if(!nonblank)throw Error('Blank fixture');for(const [id,data] of shadowBefore)if(data!==shadowAfter.get(id))throw Error('Shadow pose mismatch '+id);if(!shadowBefore.size||![...before.keys()].some(k=>String(k).startsWith('outline:')))throw Error('Missing shadow/outline checks');if(samples.after!==shadowBefore.size||samples.before<samples.after)throw Error('Unexpected preparation counts '+JSON.stringify(samples));return {productionTypes:[...types],poseSamples:samples,renderTargets:before.size,shadowPalettesCompared:shadowBefore.size,pixelsCompared:pixels,differingChannels:0,materialVisitsBefore:visits,materialBindingsAfter:unique,frameCounters:adventurePartyCombatPerformance.snapshot().counters};
  }finally{for(const restore of restoreSamples)restore();api.draw=old;api.liveShadow=oldShadow;api.gpuOutline=oldOutline;globalThis.adventurePartyFramePosePilot=prior;}
 });require('node:fs').writeFileSync(process.argv.includes('--mage')?'docs/unit-frame-pose-mage-r498.json':'docs/unit-frame-pose-expansion-r498.json',JSON.stringify(result,null,2)+'\n');console.log(result);
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
