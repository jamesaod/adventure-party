const fs = require('node:fs');
const {chromium} = require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async () => {
 const browser = await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}), headless:true});
 try {
  const page = await browser.newPage();
  await page.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);
  const result = await page.evaluate(async () => {
   const moduleUrl = new URL('./js/combat-webgl.mjs?v=scroll-pacing1', location.href).href;
   const source = `onmessage = async ({data}) => {
    let stage='import', renderer;
    try {
     const {createCombatRenderer}=await import(data.moduleUrl);
     stage='create';
     const THREE=await import(new URL('../assets/vendor/three/three.module.min.js',data.moduleUrl).href); const pending=[]; const host={createCanvas:(w=1,h=1)=>new OffscreenCanvas(w,h),requestDraw:()=>{},publishDiagnostic:()=>{},loadTexture:(url,onLoad)=>{const texture=new THREE.Texture();pending.push(fetch(new URL(url,data.baseUrl)).then(r=>{if(!r.ok)throw Error('Asset '+r.status);return r.blob();}).then(blob=>createImageBitmap(blob,{imageOrientation:'flipY',premultiplyAlpha:'none',colorSpaceConversion:'none'})).then(image=>{texture.image=image;texture.needsUpdate=true;onLoad?.(texture);}));return texture;}}; renderer=createCombatRenderer(data.canvas,new OffscreenCanvas(64,64),{host}); await Promise.all(pending);
     stage='begin';
     renderer.begin({environment:{time:performance.now(),weather:null,solar:null,hidden:false,reducedMotion:false,groundCoverEnabled:true},width:64,height:64,zoom:1,anchor:{x:0,y:0},matrix:[1,0,0,1,0,0]});
     stage='end';renderer.end();
     postMessage({ok:true,stage,backend:renderer.diagnostics().backend});
    } catch(e) {postMessage({ok:false,stage,error:e.message,stack:e.stack});}
    finally {try{renderer?.dispose();}catch{}}
   };`;
   const url=URL.createObjectURL(new Blob([source],{type:'text/javascript'}));
   const worker=new Worker(url,{type:'module'});
   const canvas=document.createElement('canvas');canvas.width=canvas.height=64;
   const offscreen=canvas.transferControlToOffscreen();
   try {return await new Promise((resolve,reject)=>{
    const timer=setTimeout(()=>reject(Error('Worker readiness timeout')),20000);
    worker.onmessage=({data})=>{clearTimeout(timer);resolve(data);};
    worker.onerror=e=>{clearTimeout(timer);reject(Error(e.message));};
    worker.postMessage({moduleUrl,baseUrl:location.href,canvas:offscreen},[offscreen]);
   });} finally {worker.terminate();URL.revokeObjectURL(url);}
  });
  if(process.argv[2])fs.writeFileSync(process.argv[2],JSON.stringify(result,null,2));
  console.log(JSON.stringify(result,null,2)); if(!result.ok)throw Error('Worker host readiness failed: '+result.error);
 } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});


