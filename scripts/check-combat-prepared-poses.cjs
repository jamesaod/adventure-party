const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const p=await browser.newPage();await p.goto('http://127.0.0.1:8276/');await p.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 await p.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 console.log(await p.evaluate(async()=>{
  const {directUnitFrame,sampleDirectPose}=await import('./js/combat-direct-units.mjs'),{createPreparedPoseCache}=await import('./js/combat-prepared-pose.mjs');
  const inputs=[],original=adventurePartyDirectUnits.liveShadow;
  adventurePartyDirectUnits.liveShadow=function(image,entity,width){const frame=directUnitFrame(image);if(frame?.asset.preparedPoseSafe)inputs.push({frame,entity,width});return original.apply(this,arguments);};
  try{draw();await new Promise(requestAnimationFrame);}finally{adventurePartyDirectUnits.liveShadow=original;}
  if(!inputs.length)throw Error('No eligible Workshop rigs found');
  const state=root=>{const out=[];root.traverse(n=>out.push([...n.position.toArray(),...n.quaternion.toArray(),...n.scale.toArray(),...n.matrixWorld.elements,n.visible,...(n.morphTargetInfluences||[])]));return JSON.stringify(out);};
  let checks=0;for(const {frame,entity,width} of inputs){
   const a={...entity,walkPresentation:{...entity.walkPresentation,seconds:.2},alive:true},b={...entity,walkPresentation:{...entity.walkPresentation,seconds:.65},alive:true};
   const cache=createPreparedPoseCache(),pa=sampleDirectPose(frame,a,.2,100000,width),expectedA=state(pa.asset.group);cache.save(a,frame,width,1,pa);
   const pb=sampleDirectPose(frame,b,.65,100000,width),expectedB=state(pb.asset.group);cache.save(b,frame,width,1,pb);
   if(expectedA===expectedB)throw Error('Fixture did not produce different animated poses');
   cache.use(a,frame,width,1,pose=>{if(!pose||state(pose.asset.group)!==expectedA)throw Error('Actor A pose mismatch');});
   if(state(pb.asset.group)!==expectedB)throw Error('Actor B was overwritten');
   const again=sampleDirectPose(frame,b,.65,100000,width);if(state(again.asset.group)!==expectedB)throw Error('Sampler controller state corrupted');
   cache.use(b,frame,width,1,pose=>{if(!pose||state(pose.asset.group)!==expectedB)throw Error('Actor B pose mismatch');});checks++;
  }return {productionRigIsolationChecks:checks};
 }));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
