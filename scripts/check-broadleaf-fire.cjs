const {chromium}=require(process.env.PLAYWRIGHT_MODULE);
(async()=>{const b=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});try{const p=await b.newPage({viewport:{width:800,height:700}}),errors=[];p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(m.type()==='error'&&/shader|VALIDATE|WebGL|ERROR: 0/.test(m.text()))errors.push(m.text());});await p.route('**/fire-integration-check',r=>r.fulfill({contentType:'text/html',body:'<html><script type="importmap">{"imports":{"three":"/assets/vendor/three/three.module.min.js"}}</script><body style="margin:0"></body></html>'}));await p.goto('http://127.0.0.1:8276/fire-integration-check');
console.log(await p.evaluate(async()=>{
 const T=await import('/assets/vendor/three/three.module.min.js'),{createCombatFirTrees}=await import('/js/combat-fir-trees.mjs'),{solarState}=await import('/js/solar-clock.mjs');
 const assets=await createCombatFirTrees({includeFirs:false}),gpu=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});gpu.setSize(800,700);gpu.setClearColor(0x29302a,1);document.body.append(gpu.domElement);
 const host={treeScene(fn){fn(gpu,{zoom:1,anchor:{x:400,y:570},width:800,height:700});}};
 const result=[];
 for(const variant of [5,11,17,23,29,35])for(let view=0;view<6;view++){
  assets.get(variant,view*2,{solar:solarState(12),burning:true,firePhaseValue:.3,motionTime:12,viewRotation:view,direct:{host,center:{x:400,y:570},scale:1.7}});
  result.push(variant+':'+view);
 }
 window.fixtureAssets=assets;window.fixtureGpu=gpu;
 return {renders:result.length,diagnostics:assets.fireDiagnostics()};
}));await p.screenshot({path:__dirname+'/renderer-fire.png'});console.log({errors});if(errors.length)throw Error(errors.join('\n'));await p.evaluate(()=>{fixtureAssets.dispose();fixtureGpu.dispose();});}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1;});

