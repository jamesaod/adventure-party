const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});
 await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const result=await page.evaluate(async()=>{
  const T=await import('./assets/vendor/three/three.module.min.js'),{directUnitFrame,sampleDirectPose}=await import('./js/combat-direct-units.mjs'),{snapshotGpuCaster}=await import('./js/combat-gpu-casters.mjs');
  let input;const original=adventurePartyDirectUnits.liveShadow;
  adventurePartyDirectUnits.liveShadow=function(image,entity,width){const frame=directUnitFrame(image);if(entity.repositoryMobId==='wood-elf-archer'&&frame?.asset.workshopSample)input={frame,entity,width};return original.apply(this,arguments);};
  try{await presentCombatFrame();}finally{adventurePartyDirectUnits.liveShadow=original;}
  if(!input)throw Error('Production Wood Elf Archer not captured');
  const {frame,entity,width}=input,root=frame.asset.group,parent=root.parent;
  const renderer=new T.WebGLRenderer({antialias:false}),target=new T.WebGLRenderTarget(256,256),scene=new T.Scene();renderer.setRenderTarget(target);renderer.setSize(256,256,false);
  const bundles=[];root.traverse(n=>{if(n.name==='QuiverArrowBundle')bundles.push(n);});if(bundles.length!==1)throw Error('Unexpected quiver topology');
  const bundle=bundles[0],priorVisible=bundle.visible,stats=[];
  const actor={...entity,alive:true,walkPresentation:{seconds:.2},missileAmmoQuantity:20};
  sampleDirectPose(frame,actor,.2,100000,width);scene.add(root);
  const mask=new T.MeshBasicMaterial({color:0xffffff,side:T.DoubleSide});
  const read=()=>{const pixels=new Uint8Array(256*256*4);renderer.readRenderTargetPixels(target,0,0,256,256,pixels);return pixels;};
  try{
   for(const pass of ['body','outline']){
    scene.overrideMaterial=pass==='outline'?mask:null;
    for(let i=0;i<30;i++)renderer.render(scene,frame.asset.camera);
    bundle.visible=true;renderer.render(scene,frame.asset.camera);const baseline=read(),bodyCalls=renderer.info.render.calls;
    bundle.visible=false;renderer.render(scene,frame.asset.camera);const strippedCalls=renderer.info.render.calls;
    if(!baseline.some((v,i)=>i%4===3&&v>0))throw Error("Blank render fixture");
    const full=[],stripped=[];for(let i=0;i<30;i++){
     for(const enabled of i%2?[false,true]:[true,false]){bundle.visible=enabled;const start=performance.now();for(let j=0;j<100;j++)renderer.render(scene,frame.asset.camera);(enabled?full:stripped).push((performance.now()-start)/100);}
    }
    bundle.visible=true;renderer.render(scene,frame.asset.camera);const restored=read();let mismatches=0;for(let i=0;i<baseline.length;i++)if(baseline[i]!==restored[i])mismatches++;
    if(mismatches)throw Error('Restoring quiver changed rendered pixels');
    const median=a=>a.sort((a,b)=>a-b)[Math.floor(a.length/2)];stats.push({pass,bodyCalls,strippedCalls,fullMedianMs:median(full),withoutQuiverMedianMs:median(stripped),restoredPixelMismatches:mismatches});
   }
   bundle.visible=true;const shadow=snapshotGpuCaster(root,frame.asset.camera);
   const states=[];for(const ammo of [0,1,2,4,20]){actor.missileAmmoQuantity=ammo;sampleDirectPose(frame,actor,.2,100000,width);let count=0;bundle.traverseVisible(n=>{if(n.isMesh)count++;});states.push({ammo,visibleSpareMeshes:count});}
   return {unit:entity.repositoryMobId,scope:'Single production appearance; temporary quiver omission measures an upper bound, not a visually acceptable optimization',batchesPerMode:30,rendersPerBatch:100,stats,shadowMeshParts:shadow.parts.length,ammoStates:states,gpuTiming:false};
  }finally{bundle.visible=priorVisible;scene.remove(root);if(parent)parent.add(root);mask.dispose();target.dispose();renderer.dispose();}
 });require('node:fs').writeFileSync('docs/unit-submission-pilot-r495.json',JSON.stringify(result,null,2)+'\n');console.log(JSON.stringify(result,null,2));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
