const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_PATH||'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});
 try{
  const page=await browser.newPage();
  await page.route('**/tree-assets-check',r=>r.fulfill({contentType:'text/html',body:'<!doctype html><link rel="icon" href="data:,"><script type="importmap">{"imports":{"three":"./assets/vendor/three/three.module.min.js","three/webgpu":"./assets/vendor/three-webgpu/three.webgpu.min.js","three/tsl":"./assets/vendor/three-webgpu/three.tsl.min.js","three/addons/":"./assets/vendor/three/addons/"}}</script>'}));
  await page.goto((process.env.COMBAT_BASE_URL||'http://127.0.0.1:8276/')+'tree-assets-check');
  const report=await page.evaluate(async()=>{
   const {createCombatFirTrees}=await import('./js/combat-fir-trees.mjs');
   const errors=[],outputs=[],cache=[];console.error=(...a)=>errors.push(a.join(' '));
   for(const backend of ['webgl','webgpu']){
    const owner=await createCombatFirTrees({familyIds:[],backend});
    try{
     const frames=[];
     for(const [variant,rotation,snowAmount] of [[0,0,0],[2,3,0],[0,0,.5]]){
      const result=owner.get(variant,rotation,{snowAmount}),repeat=owner.get(variant,rotation,{snowAmount});
      cache.push(result===repeat);
      const pixels=result.body.getContext('2d').getImageData(0,0,result.body.width,result.body.height).data;
      frames.push(pixels);
     }
     outputs.push(frames);
    }finally{owner.dispose();}
   }
   const results=outputs[0].map((a,f)=>{const b=outputs[1][f];let maxError=0,different=0,total=0,alphaDifferent=0;for(let i=0;i<a.length;i++){const d=Math.abs(a[i]-b[i]);maxError=Math.max(maxError,d);different+=d>2;total+=a[i];if(i%4===3)alphaDifferent+=d>2;}return {frame:f,maxError,different,alphaDifferent,total};});
   return {results,errors,cache};
  });
  console.log(JSON.stringify(report,null,2));
  if(report.errors.length||report.cache.some(v=>!v)||report.results.some(r=>r.different||!r.total))throw Error('Real tree asset parity failed');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
