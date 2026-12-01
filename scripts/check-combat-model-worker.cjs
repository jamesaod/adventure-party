const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{
 const page=await browser.newPage();await page.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);
 const result=await page.evaluate(async()=>{
  const source=`onmessage=async({data})=>{try{
   const {loadCombatModel}=await import(data.moduleUrl);
   const [a,b]=await Promise.all([loadCombatModel(data.modelUrl),loadCombatModel(data.modelUrl)]);
   const meshes=scene=>{const out=[];scene.traverse(o=>{if(o.isSkinnedMesh)out.push(o);});return out;};
   const am=meshes(a.scene),bm=meshes(b.scene);
   if(!am.length||am.length!==bm.length)throw Error('Expected matching skinned rigs');
   for(let i=0;i<am.length;i++){
    if(am[i]===bm[i]||am[i].geometry===bm[i].geometry||am[i].skeleton===bm[i].skeleton)throw Error('Shared mutable model resource');
    for(let j=0;j<am[i].skeleton.bones.length;j++)if(am[i].skeleton.bones[j]===bm[i].skeleton.bones[j])throw Error('Shared actor bone');
   }
   const {createWorkshopAnimationSelector}=await import(new URL('./workshop-animation-runtime.mjs',data.moduleUrl).href); const {newDraft,assignClip}=await import(new URL('./mob-workshop-core.mjs',data.moduleUrl).href); const draft=newDraft();draft.clips=[{id:'fall',duration:2}];assignClip(draft,'death',{clipId:'fall',start:0,end:2,speed:1,loop:false});let choices=0;const events=[];const select=createWorkshopAnimationSelector(draft,{random:()=>{choices++;return 0;},onDeathDuration:(actor,duration)=>events.push({duration})});const actor={alive:false,deathPresentationStartedAt:1000,inventory:[]};select(actor,'death',undefined,1500);select(actor,'death',undefined,1750);if(choices!==1||actor.deathAnimationDurationMs!==undefined||events[0].duration!==2000)throw Error('Worker animation state/output mismatch');postMessage({ok:true,animationStateAndOutput:true,skinnedMeshes:am.length,bones:am.reduce((n,m)=>n+m.skeleton.bones.length,0),animations:a.animations.length,independentRigs:true});
  }catch(e){postMessage({ok:false,error:e.message,stack:e.stack});}};`;
  const url=URL.createObjectURL(new Blob([source],{type:'text/javascript'})),worker=new Worker(url,{type:'module'});
  try{return await new Promise((resolve,reject)=>{const timeout=setTimeout(()=>reject(Error('Worker model timeout')),60000);
   worker.onmessage=e=>{clearTimeout(timeout);resolve(e.data);};worker.onerror=e=>{clearTimeout(timeout);reject(Error(e.message));};
   worker.postMessage({moduleUrl:new URL('./js/combat-model-source.mjs',location.href).href,modelUrl:new URL('./assets/models/orcs/male-orc/male-orc.glb',location.href).href});
  });}finally{worker.terminate();URL.revokeObjectURL(url);}
 });console.log(JSON.stringify(result,null,2));if(!result.ok)throw Error(result.error);
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});


