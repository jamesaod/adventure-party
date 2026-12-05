const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{
 const page=await browser.newPage();await page.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);
 const result=await page.evaluate(async()=>{
  const source=`onmessage=async({data})=>{let renderer,snow;try{
   const THREE=await import(new URL('assets/vendor/three/three.module.min.js',data.base));
   const {createSnowAccumulation}=await import(new URL('js/combat-snow.mjs?v=natural-ac1',data.base));
   const {registerCorpseSnow}=await import(new URL('js/combat-corpse-snow.mjs?v=natural-ac1',data.base));
   const {createBareBranchSnowState}=await import(new URL('js/bare-branch-snow.mjs',data.base));
   const {pressCorpseIntoSnow}=await import(new URL('js/combat-snow-footprints.mjs?v=giant-snow1',data.base));
   const {enqueueSnowCommand}=await import(new URL('js/combat-snow-commands.mjs',data.base));
   const canvas=new OffscreenCanvas(128,128);renderer=new THREE.WebGLRenderer({canvas,context:canvas.getContext('webgl2')});renderer.setSize(128,128,false);renderer.autoClear=false;
   const state={intensity:0,paused:true,showFlakes:false,revision:0};let time=1000,hidden=false,requests=0;
   snow=createSnowAccumulation(renderer,{getState:()=>state,now:()=>time,isHidden:()=>hidden,requestFrame:()=>requests++});
   const faces=[{snowEligible:1,snowHex:'0,0',points:[{x:-16,y:-16},{x:16,y:-16},{x:16,y:16},{x:-16,y:16}]}];
   snow.scene('worker-snow',[-32,-32,64,64]);snow.setGround(faces);
   const view={width:128,height:128,zoom:1,anchor:{x:64,y:64},matrix:[1,0,0,1,64,64]};
   const step=()=>{time+=100;snow.begin();for(const f of faces)snow.collect([f]);snow.end(view);};
   step();const baseline=snow.coatCoverage;const corpse={alive:false,x:0,y:0},corpseAmount=registerCorpseSnow(corpse),branches=createBareBranchSnowState();branches.update('tree',true,snow.branchClock);state.paused=false;state.intensity=1;for(let i=0;i<40;i++)step();
   const accumulated=snow.coatProgress,amount=snow.hexes.get('0,0').amount;
   if(!(accumulated>0)||!(amount>0))throw Error('Production snow did not accumulate');
   if(!(corpseAmount.value>0)||!(branches.update('tree',true,snow.branchClock)>0))throw Error('Snow consumers did not advance');
   const body=new THREE.Mesh(new THREE.BoxGeometry(2,2,2),new THREE.MeshBasicMaterial());pressCorpseIntoSnow(body,corpse,new THREE.Matrix4().set(1,0,0,0,0,0,1,0,0,1,0,0,0,0,0,1));step();if(!snow.hasTracksForHex('0,0'))throw Error('Corpse footprint was not retained');
   const branchSeconds=state.branchClock.seconds;hidden=true;step();if(state.branchClock.seconds!==branchSeconds)throw Error('Hidden clock advanced');hidden=false;
   state.paused=true;state.intensity=0;enqueueSnowCommand(state,'fill');step();const filled=snow.coatCoverage;
   if(filled.first!==1||corpseAmount.value!==4)throw Error('Fill command failed');
   const filledResult=snow.readState({hexes:[{x:0,y:0}],groundPoints:[{x:0,y:0}]});if(filledResult.hexes[0].amount!==snow.hexes.get('0,0').amount||JSON.stringify(filledResult.groundPoints[0].coats)!==JSON.stringify(snow.sampleGround(0,0)))throw Error('Snow result mismatch');enqueueSnowCommand(state,'clear');step();const cleared=snow.coatCoverage;
   if(cleared.first!==baseline.first||cleared.second!==baseline.second||cleared.depth!==baseline.depth)throw Error('Clear did not restore field');
   if(corpseAmount.value!==0||branches.update('tree',true,snow.branchClock)!==0)throw Error('Consumer clear did not synchronize');
   if(state.commandJournal.pending.length||state.commandJournal.acknowledged!==2)throw Error('Commands not acknowledged');
   if(globalThis.adventurePartySnow!==undefined)throw Error('Worker used page-global snow state');
   postMessage({ok:true,workerOwned:true,consumersSynchronized:true,filledResult,accumulated,amount,filled,cleared,acknowledged:state.commandJournal.acknowledged,requests});
  }catch(e){postMessage({ok:false,error:e.message,stack:e.stack});}finally{snow?.dispose();renderer?.dispose();}};`;
  const url=URL.createObjectURL(new Blob([source],{type:'text/javascript'})),worker=new Worker(url,{type:'module'});
  try{return await new Promise((resolve,reject)=>{const timer=setTimeout(()=>reject(Error('Snow worker timeout')),60000);worker.onmessage=e=>{clearTimeout(timer);resolve(e.data);};worker.onerror=e=>{clearTimeout(timer);reject(Error(e.message));};worker.postMessage({base:new URL('.',location.href).href});});}finally{worker.terminate();URL.revokeObjectURL(url);}
 });console.log(JSON.stringify(result,null,2));if(!result.ok)throw Error(result.error);
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
