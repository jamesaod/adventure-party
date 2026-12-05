const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{
 const page=await browser.newPage();await page.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);
 const result=await page.evaluate(async()=>{
  const {createPresentationFrameQueue}=await import('./js/combat-presentation-frame-queue.mjs');
  const source=`onmessage=async({data})=>{let stage='import';try{
   const base=data.base;
   const {loadWorkshopCombatUnit}=await import(new URL('js/combat-workshop-unit.mjs',base));
   const {createWorkshopRepositoryMob}=await import(new URL('js/workshop-repository-mob.mjs',base));
   const {appearanceRecipeForMob}=await import(new URL('js/mob-appearance.mjs',base));
   const {directUnitFrame,sampleDirectPose}=await import(new URL('js/combat-direct-units.mjs?v=outline-reuse2',base));
   stage='package';const response=await fetch(new URL('data/mobs/orc-warrior.workshop-unit.json',base));if(!response.ok)throw Error('Package '+response.status);
   const pack=await response.json(),adapter=createWorkshopRepositoryMob(pack),actor=adapter.apply({id:'worker-orc-a'},()=>.25);actor.alive=true;
   const spec=adapter.recipe(actor),recipe=appearanceRecipeForMob(actor,{...spec.model,poseProfile:spec.poseProfile,renderSettings:spec.renderSettings});
   const {createDirectFrameHandle}=await import(new URL('js/combat-frame-handle.mjs',base));stage='workshop-load';const loaded=await loadWorkshopCombatUnit(recipe,{createFrameImage:createDirectFrameHandle});
   const images=Object.values(loaded.images);if(!images.length)throw Error('No direct frames');
   const frame=directUnitFrame(images[0]);if(!frame)throw Error('No registered direct model');
   stage='pose';const sample=sampleDirectPose(frame,actor,.25,1000,100);
   const values=()=>{const out=[];sample.asset.group.traverse(n=>{if(n.isBone)out.push(...n.quaternion.toArray());});return out;};
   const before=values();sampleDirectPose(frame,actor,.65,1400,100);const after=values();
   if(!before.length||before.every((v,i)=>Math.abs(v-after[i])<1e-7))throw Error('Locomotion pose did not change');
   stage='render';
   const THREE=await import(new URL('assets/vendor/three/three.module.min.js',base));
   const {createCombatRenderer}=await import(new URL('js/combat-webgl.mjs?v=scroll-pacing1',base));
   const canvas=new OffscreenCanvas(512,512),pending=[];
   const host={createCanvas:(w=1,h=1)=>new OffscreenCanvas(w,h),requestDraw:()=>{},publishDiagnostic:()=>{},publishUnitTriangles:()=>{},loadTexture:(url,onLoad)=>{const texture=new THREE.Texture();pending.push(fetch(new URL(url,base)).then(r=>{if(!r.ok)throw Error('Texture '+r.status);return r.blob();}).then(blob=>createImageBitmap(blob,{imageOrientation:'flipY',premultiplyAlpha:'none',colorSpaceConversion:'none'})).then(image=>{texture.image=image;texture.needsUpdate=true;onLoad?.(texture);}));return texture;}};
   const gpu=createCombatRenderer(canvas,new OffscreenCanvas(512,512),{host});await Promise.all(pending);
   onmessage=({data:packet})=>{try{
    const {view,environment,walkSeconds}=packet.snapshot;
    gpu.begin({...view,environment});
    const drawn=globalThis.adventurePartyDirectUnits.draw(gpu,images[0],{entity:actor,x:256,y:390,width:183,height:229,anchor:{x:.5,y:.66},ambientPercent:100,outdoor:true,localLights:[],solar:environment.solar,pixelsPerMetre:42.67,walkSeconds});
    if(!drawn)throw Error('Production unit submission rejected');gpu.end();
    const gl=canvas.getContext('webgl2'),pixels=new Uint8Array(512*512*4);gl.readPixels(0,0,512,512,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
    const bg=pixels.slice(0,3);let painted=0;for(let i=0;i<pixels.length;i+=4)if(pixels[i]!==bg[0]||pixels[i+1]!==bg[1]||pixels[i+2]!==bg[2])painted++;
    if(painted<100)throw Error('Rendered model frame is blank');
    postMessage({ok:true,session:packet.session,sequence:packet.sequence,painted,time:environment.time,workerRendered:true,frames:images.length,bones:before.length/4,locomotionChanges:true});
   }catch(e){postMessage({ok:false,error:e.message,stack:e.stack});}};
   postMessage({ready:true});
  }catch(e){postMessage({ok:false,stage,error:e.message,stack:e.stack});}};`;
  const url=URL.createObjectURL(new Blob([source],{type:'text/javascript'})),worker=new Worker(url,{type:'module'});
  const queue=createPresentationFrameQueue({session:'workshop-worker-check',send:packet=>worker.postMessage(packet)}),received=[];
  try{return await new Promise((resolve,reject)=>{const timeout=setTimeout(()=>reject(Error('Workshop worker timeout')),120000);
   worker.onmessage=({data})=>{
    if(data.ready){
     for(let i=1;i<=3;i++)queue.submit({view:{width:512,height:512,zoom:1,anchor:{x:256,y:256},matrix:[1,0,0,1,256,256]},environment:{time:1000+i*400,weather:{amounts:{wind:i/4,rain:0}},solar:null,hidden:false,reducedMotion:false,groundCoverEnabled:true},walkSeconds:i*.25});
     return;
    }
    if(!data.ok){clearTimeout(timeout);reject(Error(data.error));return;}
    received.push(data.sequence);queue.complete(data);
    if(data.sequence===3){clearTimeout(timeout);if(received.join(',')!=='1,3'||data.time!==2200){reject(Error('Frame coalescing/environment mismatch'));return;}resolve({...data,received});}
   };
   worker.onerror=e=>{clearTimeout(timeout);reject(Error(e.message));};worker.postMessage({base:new URL('.',location.href).href});
  });}finally{queue.close();worker.terminate();URL.revokeObjectURL(url);}
 });console.log(JSON.stringify(result,null,2));if(!result.ok)throw Error(result.error);
}finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});



