const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{
 const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const report=await page.evaluate(async(noMsaa)=>{
  const T=await import('./assets/vendor/three/three.module.min.js'),api=adventurePartyDirectUnits,old=api.draw;let row,armed=false,selectedId=null;const rows=[];
  const read=(renderer,target)=>{const a=new Uint8Array(target.width*target.height*4);renderer.readRenderTargetPixels(target,0,0,target.width,target.height,a);return a;};
  function probe(renderer,scene,camera,view){
   const original=renderer.getRenderTarget(),color=renderer.getClearColor(new T.Color()),alpha=renderer.getClearAlpha(),override=scene.overrideMaterial;
   const width=original.width,height=original.height,body=new T.WebGLRenderTarget(width,height,{samples:noMsaa?0:original.samples,depthBuffer:true}),reference=new T.WebGLRenderTarget(width,height,{depthBuffer:true}),candidate=new T.WebGLRenderTarget(width,height,{depthBuffer:true}),edgeA=new T.WebGLRenderTarget(width,height,{depthBuffer:false}),edgeB=new T.WebGLRenderTarget(width,height,{depthBuffer:false});
   const mask=new T.MeshBasicMaterial({color:0xffffff,side:T.DoubleSide}),quadScene=new T.Scene(),quadCamera=new T.OrthographicCamera(-1,1,1,-1,0,1),geometry=new T.PlaneGeometry(2,2);
   const vertex='varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}';
   const copy=new T.ShaderMaterial({depthTest:false,depthWrite:false,toneMapped:false,uniforms:{source:{value:body.texture}},vertexShader:vertex,fragmentShader:'uniform sampler2D source;varying vec2 vUv;void main(){gl_FragColor=vec4(1.,1.,1.,texture2D(source,vUv).a);}'});
   const edge=new T.ShaderMaterial({depthTest:false,depthWrite:false,toneMapped:false,uniforms:{shape:{value:reference.texture},texel:{value:new T.Vector2(1/width,1/height)},radius:{value:.5/view.zoom}},vertexShader:vertex,fragmentShader:'uniform sampler2D shape;uniform vec2 texel;uniform float radius;varying vec2 vUv;void main(){float center=texture2D(shape,vUv).a,nearby=0.;for(int i=0;i<12;i++){float angle=float(i)*.5235987756;vec2 delta=vec2(cos(angle),sin(angle))*texel*radius;nearby=max(nearby,texture2D(shape,vUv+delta).a);}float opacity=max(0.,nearby-center)*.9;if(opacity<.001)discard;gl_FragColor=vec4(.2,.8,1.,opacity);}'});
   const quad=new T.Mesh(geometry,copy);quad.frustumCulled=false;quadScene.add(quad);
   const originalRender=renderer.render;
   const maskPass=()=>{scene.overrideMaterial=mask;renderer.setRenderTarget(reference);renderer.clear(true,true,false);originalRender.call(renderer,scene,camera);};
   const inventory=[];scene.traverse(o=>{if(o.isMesh)inventory.push({name:o.name,materials:Array.isArray(o.material)?o.material.length:1,groups:o.geometry.groups.length,skinned:!!o.isSkinnedMesh});});
   const prepareStart=performance.now(),sources=[];scene.updateMatrixWorld(true);
   scene.traverseVisible(o=>{if(!o.isMesh||o.isSkinnedMesh||o.isInstancedMesh||o.morphTargetInfluences?.length||Array.isArray(o.material)||!o.material.visible||!o.layers.test(camera.layers))return;const g=o.geometry,p=g.attributes.position;if(!p)return;const total=g.index?.count??p.count,start=Math.max(0,g.drawRange.start),end=Math.min(total,start+g.drawRange.count);if(end<=start)return;sources.push({mesh:o,position:p,index:g.index,start,end,offset:0});});
   let vertexCount=0,indexCount=0;for(const x of sources){x.offset=vertexCount;vertexCount+=x.position.count;indexCount+=x.end-x.start;}
   const mergedGeometry=new T.BufferGeometry(),positions=new Float32Array(vertexCount*3),indices=new Uint32Array(indexCount);let at=0;for(const x of sources)for(let i=x.start;i<x.end;i++)indices[at++]=x.offset+(x.index?x.index.getX(i):i);
   const attribute=new T.BufferAttribute(positions,3).setUsage(T.DynamicDrawUsage);mergedGeometry.setAttribute('position',attribute);mergedGeometry.setIndex(new T.BufferAttribute(indices,1));const mergedMesh=new T.Mesh(mergedGeometry,mask);mergedMesh.frustumCulled=false;
   const setupMs=performance.now()-prepareStart,vector=new T.Vector3(),matrix=new T.Matrix4(),inverse=new T.Matrix4();let prepMs=0,renderMs=0,iterations=0;
   const copyPass=()=>{const begin=performance.now();inverse.copy(scene.matrixWorld).invert();for(const x of sources){matrix.multiplyMatrices(inverse,x.mesh.matrixWorld);for(let i=0;i<x.position.count;i++){vector.fromBufferAttribute(x.position,i).applyMatrix4(matrix);vector.toArray(positions,(x.offset+i)*3);}}attribute.needsUpdate=true;
    const saved=sources.map(x=>[x.mesh,x.mesh.material]);for(const [o] of saved)o.material=hidden;scene.add(mergedMesh);const prepared=performance.now();
    try{renderer.setRenderTarget(candidate);renderer.clear(true,true,false);scene.overrideMaterial=mask;originalRender.call(renderer,scene,camera);}finally{scene.remove(mergedMesh);for(const [o,m] of saved)o.material=m;}const end=performance.now();prepMs+=prepared-begin;renderMs+=end-prepared;iterations++;};
   const hidden=new T.MeshBasicMaterial({visible:false});

   try{
    renderer.setClearColor(0,0);scene.overrideMaterial=override;renderer.setRenderTarget(body);renderer.clear(true,true,false);originalRender.call(renderer,scene,camera);
    const bodyBefore=read(renderer,body);
    maskPass();copyPass();const a=read(renderer,reference),b=read(renderer,candidate);let shapeDifferences=0,shapeMax=0,nonblank=0;
    for(let i=3;i<a.length;i+=4){const d=Math.abs(a[i]-b[i]);if(d)shapeDifferences++;shapeMax=Math.max(shapeMax,d);if(a[i])nonblank++;}if(!nonblank)throw Error('Blank silhouette fixture');
    quad.material=edge;for(const [source,target] of [[reference,edgeA],[candidate,edgeB]]){edge.uniforms.shape.value=source.texture;renderer.setRenderTarget(target);renderer.clear(true,false,false);originalRender.call(renderer,quadScene,quadCamera);}
    const ea=read(renderer,edgeA),eb=read(renderer,edgeB);let edgeDifferences=0,edgeMax=0,referenceEdgePixels=0;for(let i=3;i<ea.length;i+=4){const d=Math.abs(ea[i]-eb[i]);if(d)edgeDifferences++;edgeMax=Math.max(edgeMax,d);if(ea[i])referenceEdgePixels++;}
    if(sources.length<2)throw Error('Insufficient rigid attachments');
    const counts={};for(const [name,fn] of [['reference',maskPass],['reuseCopy',copyPass]]){renderer.info.reset();fn();counts[name]=renderer.info.render.calls;}
    prepMs=0;renderMs=0;iterations=0;const timings={reference:[],reuseCopy:[]};for(let i=0;i<20;i++){for(const name of i%2?['reuseCopy','reference']:['reference','reuseCopy']){const fn=name==='reference'?maskPass:copyPass,start=performance.now();for(let j=0;j<50;j++)fn();timings[name].push((performance.now()-start)/50);}}
    scene.overrideMaterial=override;renderer.setRenderTarget(body);renderer.clear(true,true,false);originalRender.call(renderer,scene,camera);const bodyAfter=read(renderer,body);let bodyDifferences=0;for(let i=0;i<bodyBefore.length;i++)if(bodyBefore[i]!==bodyAfter[i])bodyDifferences++;if(bodyDifferences)throw Error('Body changed after attachment experiment');
    let silhouetteHash=2166136261;for(const value of a)silhouetteHash=Math.imul(silhouetteHash^value,16777619)>>>0;
    const median=a=>a.sort((a,b)=>a-b)[Math.floor(a.length/2)];return {unit:'wood-elf-archer',bodyDifferences,silhouetteHash,attachmentMeshes:sources.length,vertexCount,indexCount,setupMs,positionUploadBytesPerUpdate:positions.byteLength,preparationMeanMs:prepMs/iterations,renderAndUploadSubmissionMeanMs:renderMs/iterations,inventory,width,height,samples:body.samples,productionSamples:original.samples,shapeDifferences,shapeMaxAlphaDifference:shapeMax,referenceEdgePixels,edgeDifferences,edgeMaxAlphaDifference:edgeMax,draws:counts,cpuMsPerPass:{reference:median(timings.reference),reuseCopy:median(timings.reuseCopy)},pixelParity:edgeDifferences===0};
   }finally{mergedGeometry.dispose();hidden.dispose();scene.overrideMaterial=override;renderer.setRenderTarget(original);renderer.setClearColor(color,alpha);for(const t of [body,reference,candidate,edgeA,edgeB])t.dispose();for(const m of [mask,copy,edge])m.dispose();geometry.dispose();}
  }
  api.draw=function(g,image,options){if(!armed||row||options.entity?.repositoryMobId!=='wood-elf-archer'||(selectedId&&options.entity.id!==selectedId))return old.apply(this,arguments);selectedId=options.entity.id;const unit=g.unitScene;
   g.unitScene=function(cb,...rest){return unit.call(this,(renderer,view)=>{const render=renderer.render;let inside=false;renderer.render=function(scene,camera){const result=render.call(this,scene,camera);if(!inside&&!row){inside=true;try{row=probe(this,scene,camera,view);}finally{inside=false;}}return result;};try{return cb(renderer,view);}finally{renderer.render=render;}},...rest);};try{return old.call(this,g,image,options);}finally{g.unitScene=unit;}
  };
  const priorWalk=new Map();
  try{for(let i=0;i<15;i++)await presentCombatFrame();
   const archers=allUnits().filter(u=>u.repositoryMobId==='wood-elf-archer');if(archers.length<2)throw Error('Need two independent production archers');for(const u of archers)priorWalk.set(u,u.walkPresentation);
   for(const [unitIndex,seconds] of [[0,0],[0,.14],[0,.43],[0,.87],[1,.63]]){const unit=archers[unitIndex];selectedId=unit.id;for(let j=0;j<archers.length;j++){const u=archers[j];u.walkPresentation={from:{x:u.x,y:u.y},to:{x:u.x,y:u.y},t:0,seconds:j===unitIndex?seconds:.31+j*.11,yawOffset:0};}armed=false;await presentCombatFrame();row=null;armed=true;await presentCombatFrame();armed=false;if(!row)throw Error('No production archer body captured');rows.push({unitId:unit.id,walkSeconds:seconds,...row});}
   return {build:'R238C500 attachment combination experiment',rows,scope:'Private non-MSAA silhouette targets, original skinned body plus CPU-transformed rigid attachments. CPU total includes fresh position preparation and GPU upload submission each iteration; GPU execution is not timed. One-time topology construction reported separately. No production changes.'};
  }finally{api.draw=old;for(const [u,w] of priorWalk)u.walkPresentation=w;}

 },process.argv.includes('--no-msaa'));require('node:fs').writeFileSync('docs/outline-attachments-prepared-transforms.json',JSON.stringify(report,null,2)+'\n');console.log(report);
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
