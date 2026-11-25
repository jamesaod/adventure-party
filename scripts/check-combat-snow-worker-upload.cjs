const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({...(process.env.BROWSER_EXECUTABLE?{executablePath:process.env.BROWSER_EXECUTABLE}:{}),headless:true});try{
 const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto(new URL('index.html?combatRenderer=webgl&combatSetup=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);
 const result=await page.evaluate(async()=>{
  const THREE=await import('./assets/vendor/three/three.module.min.js');
  const {createSnowAccumulation}=await import('./js/combat-snow.mjs?v=natural-ac1');
  const {enqueueSnowCommand}=await import('./js/combat-snow-commands.mjs');
  async function run(workerDeposits){
   const canvas=new OffscreenCanvas(512,512),renderer=new THREE.WebGLRenderer({canvas,context:canvas.getContext('webgl2')});renderer.setSize(512,512,false);renderer.autoClear=false;
   const state={paused:true,intensity:0,showFlakes:false,revision:0};let clock=1000;
   const snow=createSnowAccumulation(renderer,{workerDeposits,getState:()=>state,now:()=>clock,isHidden:()=>false,requestFrame:()=>{}});
   const faces=[0,1,2,3].map(x=>({snowEligible:1,snowHex:x+',0',points:[{x:x*16,y:16},{x:(x+1)*16,y:16},{x:(x+1)*16,y:32},{x:x*16,y:32}]}));
   snow.scene('upload-check',[0,0,64,64]);snow.setGround(faces);
   const step=()=>{clock+=50;snow.begin();snow.collect(faces);snow.end({width:512,height:512,matrix:[1,0,0,1,0,0],anchor:{x:0,y:0},zoom:1});};
   const readTarget=new THREE.WebGLRenderTarget(512,512),quad=new THREE.PlaneGeometry(2,2),material=new THREE.ShaderMaterial({depthTest:false,depthWrite:false,uniforms:{map:{value:snow.texture}},vertexShader:'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',fragmentShader:'uniform sampler2D map;varying vec2 v;void main(){gl_FragColor=texture2D(map,v);}'}),scene=new THREE.Scene(),camera=new THREE.OrthographicCamera(-1,1,1,-1,0,1);scene.add(new THREE.Mesh(quad,material));
   const read=()=>{const bytes=new Uint8Array(512*512*4);renderer.setRenderTarget(readTarget);renderer.render(scene,camera);renderer.readRenderTargetPixels(readTarget,0,0,512,512,bytes);renderer.setRenderTarget(null);return bytes;};
   try{
    step();enqueueSnowCommand(state,'fill');step();snow.melt([{x:2,y:0}],1);snow.featherMelt([{x:2,y:0}],8,1);step();
    let stats=null;if(workerDeposits){const start=performance.now();while(true){stats=[...adventurePartyWorkerPerformance].find(s=>s.name==='Snow deposition');if(stats?.error)throw Error(stats.error);if(stats?.jobs&&stats.state==='idle')break;if(performance.now()-start>15000)throw Error('Worker upload timeout');await new Promise(r=>setTimeout(r,10));step();}}
    const feather=read();enqueueSnowCommand(state,'depth',3);step();const depth=read();return {feather,depth,stats:stats?{...stats}:null};
   }finally{snow.dispose();readTarget.dispose();quad.dispose();material.dispose();renderer.dispose();}
  }
  const reference=await run(false),worker=await run(true);
  for(const key of ['feather','depth'])for(let i=0;i<reference[key].length;i++)if(reference[key][i]!==worker[key][i])throw Error(key+' GPU mismatch at '+i+': '+reference[key][i]+' vs '+worker[key][i]);
  if(!(worker.stats.fieldUploadBytes<512*512*4))throw Error('Worker still uploaded full field');
  return {gpuBytesCompared:reference.feather.length+reference.depth.length,worker:worker.stats,fullFieldBytes:512*512*4};
 });console.log(JSON.stringify({result,errors},null,2));if(errors.length)throw Error(errors.join('\n'));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
