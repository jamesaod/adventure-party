const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const report=await page.evaluate(async(noMsaa)=>{
  const T=await import('./assets/vendor/three/three.module.min.js'),api=adventurePartyDirectUnits,old=api.draw;let row,armed=false;
  const read=(renderer,target)=>{const a=new Uint8Array(target.width*target.height*4);renderer.readRenderTargetPixels(target,0,0,target.width,target.height,a);return a;};
  function probe(renderer,scene,camera,view){
   const original=renderer.getRenderTarget(),color=renderer.getClearColor(new T.Color()),alpha=renderer.getClearAlpha(),override=scene.overrideMaterial;
   const width=original.width,height=original.height,body=new T.WebGLRenderTarget(width,height,{samples:noMsaa?0:original.samples,depthBuffer:true}),reference=new T.WebGLRenderTarget(width,height,{depthBuffer:true}),candidate=new T.WebGLRenderTarget(width,height,{depthBuffer:false}),edgeA=new T.WebGLRenderTarget(width,height,{depthBuffer:false}),edgeB=new T.WebGLRenderTarget(width,height,{depthBuffer:false});
   const mask=new T.MeshBasicMaterial({color:0xffffff,side:T.DoubleSide}),quadScene=new T.Scene(),quadCamera=new T.OrthographicCamera(-1,1,1,-1,0,1),geometry=new T.PlaneGeometry(2,2);
   const vertex='varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}';
   const copy=new T.ShaderMaterial({depthTest:false,depthWrite:false,toneMapped:false,uniforms:{source:{value:body.texture}},vertexShader:vertex,fragmentShader:'uniform sampler2D source;varying vec2 vUv;void main(){gl_FragColor=vec4(1.,1.,1.,texture2D(source,vUv).a);}'});
   const edge=new T.ShaderMaterial({depthTest:false,depthWrite:false,toneMapped:false,uniforms:{shape:{value:reference.texture},texel:{value:new T.Vector2(1/width,1/height)},radius:{value:.5/view.zoom}},vertexShader:vertex,fragmentShader:'uniform sampler2D shape;uniform vec2 texel;uniform float radius;varying vec2 vUv;void main(){float center=texture2D(shape,vUv).a,nearby=0.;for(int i=0;i<12;i++){float angle=float(i)*.5235987756;vec2 delta=vec2(cos(angle),sin(angle))*texel*radius;nearby=max(nearby,texture2D(shape,vUv+delta).a);}float opacity=max(0.,nearby-center)*.9;if(opacity<.001)discard;gl_FragColor=vec4(.2,.8,1.,opacity);}'});
   const quad=new T.Mesh(geometry,copy);quad.frustumCulled=false;quadScene.add(quad);
   const originalRender=renderer.render;
   const maskPass=()=>{scene.overrideMaterial=mask;renderer.setRenderTarget(reference);renderer.clear(true,true,false);originalRender.call(renderer,scene,camera);};
   const copyPass=()=>{renderer.setRenderTarget(candidate);renderer.clear(true,false,false);quad.material=copy;originalRender.call(renderer,quadScene,quadCamera);};
   try{
    renderer.setClearColor(0,0);scene.overrideMaterial=override;renderer.setRenderTarget(body);renderer.clear(true,true,false);originalRender.call(renderer,scene,camera);
    maskPass();copyPass();const a=read(renderer,reference),b=read(renderer,candidate);let shapeDifferences=0,shapeMax=0,nonblank=0;
    for(let i=3;i<a.length;i+=4){const d=Math.abs(a[i]-b[i]);if(d)shapeDifferences++;shapeMax=Math.max(shapeMax,d);if(a[i])nonblank++;}if(!nonblank)throw Error('Blank silhouette fixture');
    quad.material=edge;for(const [source,target] of [[reference,edgeA],[candidate,edgeB]]){edge.uniforms.shape.value=source.texture;renderer.setRenderTarget(target);renderer.clear(true,false,false);originalRender.call(renderer,quadScene,quadCamera);}
    const ea=read(renderer,edgeA),eb=read(renderer,edgeB);let edgeDifferences=0,edgeMax=0,referenceEdgePixels=0;for(let i=3;i<ea.length;i+=4){const d=Math.abs(ea[i]-eb[i]);if(d)edgeDifferences++;edgeMax=Math.max(edgeMax,d);if(ea[i])referenceEdgePixels++;}
    const counts={};for(const [name,fn] of [['reference',maskPass],['reuseCopy',copyPass]]){renderer.info.reset();fn();counts[name]=renderer.info.render.calls;}
    const timings={reference:[],reuseCopy:[]};for(let i=0;i<20;i++){for(const name of i%2?['reuseCopy','reference']:['reference','reuseCopy']){const fn=name==='reference'?maskPass:copyPass,start=performance.now();for(let j=0;j<50;j++)fn();timings[name].push((performance.now()-start)/50);}}
    const median=a=>a.sort((a,b)=>a-b)[Math.floor(a.length/2)];return {unit:'wood-elf-archer',width,height,samples:body.samples,productionSamples:original.samples,shapeDifferences,shapeMaxAlphaDifference:shapeMax,referenceEdgePixels,edgeDifferences,edgeMaxAlphaDifference:edgeMax,draws:counts,cpuMsPerPass:{reference:median(timings.reference),reuseCopy:median(timings.reuseCopy)},pixelParity:edgeDifferences===0};
   }finally{scene.overrideMaterial=override;renderer.setRenderTarget(original);renderer.setClearColor(color,alpha);for(const t of [body,reference,candidate,edgeA,edgeB])t.dispose();for(const m of [mask,copy,edge])m.dispose();geometry.dispose();}
  }
  api.draw=function(g,image,options){if(!armed||row||options.entity?.repositoryMobId!=='wood-elf-archer')return old.apply(this,arguments);const unit=g.unitScene;
   g.unitScene=function(cb,...rest){return unit.call(this,(renderer,view)=>{const render=renderer.render;let inside=false;renderer.render=function(scene,camera){const result=render.call(this,scene,camera);if(!inside&&!row){inside=true;try{row=probe(this,scene,camera,view);}finally{inside=false;}}return result;};try{return cb(renderer,view);}finally{renderer.render=render;}},...rest);};try{return old.call(this,g,image,options);}finally{g.unitScene=unit;}
  };
  try{for(let i=0;i<15;i++)await presentCombatFrame();armed=true;await presentCombatFrame();if(!row)throw Error('No production archer body captured');return {build:'R238C498',...row,scope:'Isolated best-case aligned crop, same production pose/camera/materials, full occlusion coverage. CPU submission only; no whole-game or GPU-time claim. Copy cost excludes retaining body targets, mixed-unit isolation and remapping/padding.'};}finally{api.draw=old;}
 },process.argv.includes('--no-msaa'));require('node:fs').writeFileSync(process.argv.includes('--no-msaa')?'docs/body-silhouette-reuse-control-r498.json':'docs/body-silhouette-reuse-r498.json',JSON.stringify(report,null,2)+'\n');console.log(report);
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
