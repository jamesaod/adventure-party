import {createSnowDepositClient} from './combat-snow-deposit-client.mjs';
import {captureSnowResults} from './combat-snow-results.mjs';
import {createBrowserSnowHost} from './combat-snow-host.mjs';
import {pendingSnowCommands,acknowledgeSnowCommands,createSnowCommandReceiver} from './combat-snow-commands.mjs';
import {createHeatStepper} from './combat-heat-stepper.mjs';
import {SNOW_PARTICLE_LIMIT,SNOW_KICKUP_LIMIT,snowfallParticleRate} from './combat-snow-density.mjs';
import {updateSnowKickup,clearSnowKickup} from './combat-snow-kickup.mjs';
import {createFootprintLayer,clearCorpseDepressions,clearSnowFootprints,setFootprintCells,meltFootprints} from './combat-snow-footprints.mjs?v=giant-snow1';
import {createSnowDepositBatch} from './combat-snow-deposits.mjs?v=fine-grains1';
import {corpseSnowElapsed,resetCorpseSnow,advanceCorpseSnow,adjustCorpseSnow,meltCorpseSnow,fillCorpseSnow} from './combat-corpse-snow.mjs?v=natural-ac1';
import {combatPerformance as perf} from './combat-performance.mjs';
import {createHexSnow} from './combat-snow-state.mjs?v=water1';
import {createSnowCoatCoverage,createSnowDepositionClock,snowBrushAtlas,SNOW_BRUSHES,SNOW_BRUSH_SIZE,SNOW_GRAIN_RATE_SCALE} from './combat-snow-coats.mjs?v=natural-ac1';
import {snowExposureAt,snowShelterRevision,snowShelterChange,SNOW_SHELTER_GLSL,snowShelterUniforms} from './combat-snow-shelter.mjs?v=natural-ac1';
import {snowFootprintRevision} from './combat-snow-footprints.mjs?v=giant-snow1';
import {snowDepthMetres,SNOW_LAYER_METRES} from './combat-snow-depth.mjs?v=shore-snow1';
import * as THREE from '../assets/vendor/three/three.module.min.js';
// Persistent particle deposition. Hex means still drive footprints/canopy state.
export function createSnowAccumulation(renderer,host=createBrowserSnowHost()){
 let depositEpoch=0,workerMelts=[];
 const depositWorker=createSnowDepositClient({enabled:host.workerDeposits??typeof document!=='undefined',wake:()=>host.requestFrame()});
 const commandReceiver=createSnowCommandReceiver();let commandSession=null;
 const snowMaterial=(name,parameters)=>renderer.combatMaterials?.[name]?.(parameters)||new THREE.ShaderMaterial(parameters);
 const snowPoints=(geometry,material)=>renderer.combatPoints?.(geometry,material)||new THREE.Points(geometry,material);
 const target=new THREE.WebGLRenderTarget(1024,1024,{depthBuffer:false,stencilBuffer:false});
 const bounds=new THREE.Vector4(-2048,-2048,4096,4096),scene=new THREE.Scene(),camera=new THREE.OrthographicCamera(-1,1,1,-1,0,1);
 const heatStepper=createHeatStepper(),coats=createSnowCoatCoverage(),depositionClock=createSnowDepositionClock();let coatGroundReady=false;
 let waterSource=null,waterMaskDirty=true;
 const waterMask=new THREE.DataTexture(new Uint8Array([255,255,255,255]),1,1,THREE.RGBAFormat);waterMask.minFilter=waterMask.magFilter=THREE.NearestFilter;waterMask.needsUpdate=true;
 const waterGeometry=new THREE.PlaneGeometry(2,2),waterMaterial=snowMaterial('snowCopy',{transparent:true,depthTest:false,depthWrite:false,toneMapped:false,blending:THREE.CustomBlending,blendEquation:THREE.MinEquation,blendEquationAlpha:THREE.MinEquation,blendSrc:THREE.OneFactor,blendDst:THREE.OneFactor,blendSrcAlpha:THREE.OneFactor,blendDstAlpha:THREE.OneFactor,uniforms:{mask:{value:waterMask}},vertexShader:'varying vec2 uvMask;void main(){uvMask=uv;gl_Position=vec4(position.xy,0.,1.);}',fragmentShader:'uniform sampler2D mask;varying vec2 uvMask;void main(){gl_FragColor=texture2D(mask,uvMask);}'}),waterScene=new THREE.Scene();waterScene.add(new THREE.Mesh(waterGeometry,waterMaterial));
 function updateWaterMask(){
  const field=coats.takeAccumulationLimits(waterMaskDirty);if(!field)return null;
  waterMaskDirty=false;
  const resized=waterMask.image.width!==field.width||waterMask.image.height!==field.height;
  if(resized)waterMask.dispose();
  waterMask.image={data:field.data,width:field.width,height:field.height};waterMask.clearUpdateRanges();
  // Bound driver calls when flooding touches many separate rows. Full uploads
  // reuse the retained bytes too; they never allocate/rescan the whole field.
  const full=field.full||resized||field.rows.length>128;
  if(!full)for(const range of field.rows)waterMask.addUpdateRange(range.start,range.count);
  waterMask.needsUpdate=true;
  perf.count('snowWaterMaskUploadBytes',full?field.data.byteLength:field.rows.reduce((n,r)=>n+r.count,0));
  return field;
 }
 function maskWater(changedOnly=false){
  if(!coatGroundReady)return;
  const field=updateWaterMask();if(changedOnly&&!field)return;
  const old=renderer.getRenderTarget(),scissor=target.scissor.clone(),scissorTest=target.scissorTest;
  const rect=changedOnly?field?.rect:null;
  if(rect){target.scissor.set(rect.x,rect.y,rect.width,rect.height);target.scissorTest=true;}
  try{renderer.setRenderTarget(target);renderer.render(waterScene,camera);perf.count('snowWaterMaskPasses');}
  finally{target.scissor.copy(scissor);target.scissorTest=scissorTest;renderer.setRenderTarget(old);}
 }
 function syncWater(){
  if(!coatGroundReady)return;
  const changed=coats.restrictWater(waterSource?.());if(!changed&&!waterMaskDirty)return;
  // CPU eligibility and worker mutation revisions remain current even when the
  // empty GPU snow target needs neither an upload nor a masking draw.
  if(hasCoverage){maskWater(true);surfaceRevision++;}
  else perf.count('snowWaterMaskEmptySkips');
  depositionClock.prime(coats.coverage.texels);
 }
 function syncExposure(){if(coatGroundReady&&coats.setExposureField(snowShelterRevision(),snowExposureAt,snowShelterChange()))surfaceRevision++;}
 const atlas=new THREE.DataTexture(snowBrushAtlas(),SNOW_BRUSHES.length*SNOW_BRUSH_SIZE,SNOW_BRUSH_SIZE);atlas.minFilter=atlas.magFilter=THREE.NearestFilter;atlas.generateMipmaps=false;atlas.needsUpdate=true;
 const batch=createSnowDepositBatch(32768*SNOW_GRAIN_RATE_SCALE,{grainScale:SNOW_GRAIN_RATE_SCALE}),texelSize=new THREE.Vector2(1/1024,1/1024);
 const geometry=new THREE.BufferGeometry();geometry.setAttribute('position',new THREE.BufferAttribute(batch.positions,3).setUsage(THREE.DynamicDrawUsage));geometry.setDrawRange(0,0);geometry.setAttribute('coat',new THREE.BufferAttribute(batch.coats,2).setUsage(THREE.DynamicDrawUsage));
 const material=snowMaterial('snowDeposit',{transparent:true,depthTest:false,depthWrite:false,toneMapped:false,
 blending:THREE.CustomBlending,blendEquation:THREE.AddEquation,blendSrc:THREE.OneFactor,blendDst:THREE.OneFactor,
 uniforms:{...snowShelterUniforms,groundAllowed:{value:waterMask},bounds:{value:bounds},brushes:{value:atlas}},
 vertexShader:'uniform vec4 bounds;attribute vec2 coat;varying vec2 vCoat;void main(){vCoat=coat;gl_Position=vec4((position.xy-bounds.xy)/bounds.zw*2.-1.,0.,1.);gl_PointSize=position.z;}',
 fragmentShader:SNOW_SHELTER_GLSL+'uniform vec4 bounds;uniform sampler2D brushes,groundAllowed;varying vec2 vCoat;void main(){if(texelFetch(groundAllowed,ivec2(gl_FragCoord.xy),0).r<.001)discard;if(vCoat.y<0.)discard;vec2 world=bounds.xy+gl_FragCoord.xy/vec2(textureSize(groundAllowed,0))*bounds.zw;if(firSnowExposure(world)<=0.)discard;float dose=texture2D(brushes,vec2((vCoat.x+gl_PointCoord.x)/16.,1.-gl_PointCoord.y)).r;if(dose<=0.)discard;vec3 layer=vec3(1.-step(.5,vCoat.y),step(.5,vCoat.y)*(1.-step(1.5,vCoat.y)),step(1.5,vCoat.y));gl_FragColor=vec4(dose*layer,0.);}' });
 const coverageMesh=snowPoints(geometry,material);coverageMesh.frustumCulled=false;scene.add(coverageMesh);
 const flakesGeometry=new THREE.BufferGeometry(),flakePositions=new Float32Array((SNOW_PARTICLE_LIMIT+SNOW_KICKUP_LIMIT+512)*3);flakesGeometry.setAttribute('position',new THREE.BufferAttribute(flakePositions,3).setUsage(THREE.DynamicDrawUsage));
 const steamStages=new Float32Array(SNOW_PARTICLE_LIMIT+SNOW_KICKUP_LIMIT+512);flakesGeometry.setAttribute('steamStage',new THREE.BufferAttribute(steamStages,1).setUsage(THREE.DynamicDrawUsage));let warmGrains=[];const warmGrainTimes=new Map();
 const flakesMaterial=snowMaterial('snowFlake',{transparent:true,depthTest:false,depthWrite:false,
 uniforms:{view:{value:new THREE.Matrix3()},anchor:{value:new THREE.Vector2()},zoom:{value:1},size:{value:new THREE.Vector2()}},
 vertexShader:`uniform mat3 view;uniform vec2 anchor,size;uniform float zoom;attribute float steamStage;varying float puff;void main(){vec2 p=(view*vec3(position.xy,1.)).xy-vec2(0.,position.z);p=anchor+(p-anchor)*zoom;gl_Position=vec4(p.x/size.x*2.-1.,1.-p.y/size.y*2.,0.,1.);puff=steamStage;gl_PointSize=puff>0.?clamp((5.+puff*12.)*zoom,3.,24.):clamp(2.5*zoom,1.5,4.);}`,
 fragmentShader:`varying float puff;void main(){float a=1.-smoothstep(puff>0.?0.:.15,.5,length(gl_PointCoord-.5));gl_FragColor=vec4(puff>0.?vec3(1.):vec3(.85,.9,1.),a*(puff>0.?(1.-puff)*.75:.8));}`});
 const flakes=snowPoints(flakesGeometry,flakesMaterial),flakeScene=new THREE.Scene();flakes.frustumCulled=false;flakeScene.add(flakes);
 const snowState=createHexSnow();setFootprintCells(snowState.hexes,(x,y)=>snowDepthMetres(coats.sampleDepthWorld(x,y)));
 const footprints=createFootprintLayer(renderer,bounds);
 const meltGeometry=new THREE.BufferGeometry(),meltMaterial=snowMaterial('snowMelt',{transparent:true,blending:THREE.CustomBlending,blendSrc:THREE.SrcAlphaFactor,blendDst:THREE.OneMinusSrcAlphaFactor,blendSrcAlpha:THREE.ZeroFactor,blendDstAlpha:THREE.OneMinusSrcAlphaFactor,depthTest:false,depthWrite:false,side:THREE.DoubleSide,uniforms:{bounds:{value:bounds},amount:{value:1},coatColor:{value:new THREE.Vector3()}},vertexShader:'uniform vec4 bounds;void main(){gl_Position=vec4((position.xy-bounds.xy)/bounds.zw*2.-1.,0.,1.);}',fragmentShader:'uniform float amount;uniform vec3 coatColor;void main(){gl_FragColor=vec4(coatColor,amount);}'});
 const meltMesh=new THREE.Mesh(meltGeometry,meltMaterial),meltScene=new THREE.Scene();meltMesh.frustumCulled=false;meltScene.add(meltMesh);
 let hasCoverage=false,surfaceRevision=0;
 let fullFaces=null,heat=[],pendingMelt=[],pendingFeather=[],landed=[];
 function melt(keys,amount){
  if(amount<=0)return;
  if(depositWorker.available)workerMelts.push({keys:[...keys],amount});else applyMelt(keys,amount);
 }
 function applyMelt(keys,amount,fieldApplied=false){if(amount<=0)return;meltCorpseSnow(keys,amount);if(!hasCoverage&&coats.progress<=0&&!coats.hasDepth)return;surfaceRevision++;if(!fieldApplied)coats.melt(keys,amount);meltFootprints(keys,amount);const vertices=[];for(const key of new Set(keys)){snowState.melt(key,amount);const cell=snowState.hexes.get(key);if(cell)for(const t of cell.triangles)for(const p of [t.a,t.b,t.c])vertices.push(p.x,p.y,0);}if(!vertices.length)return;perf.count('snowMeltPasses');meltGeometry.dispose();meltGeometry.setAttribute('position',new THREE.Float32BufferAttribute(vertices,3));meltMaterial.uniforms.amount.value=amount;const old=renderer.getRenderTarget();renderer.setRenderTarget(target);renderer.render(meltScene,camera);renderer.setRenderTarget(old);}

 function adjustDepth(inches){
  if(inches===0)return; // A zero adjustment must not scan/reupload the entire snow field.
  const delta=inches*.0254/SNOW_LAYER_METRES,field=coats.adjustDepth(delta);uploadCoats(field);
  for(const cell of snowState.hexes.values()){const t=cell.triangles[0],x=(t.a.x+t.b.x+t.c.x)/3,y=(t.a.y+t.b.y+t.c.y)/3;cell.amount=Math.min(1,snowDepthMetres(coats.sampleDepthWorld(x,y))/SNOW_LAYER_METRES);}
  adjustCorpseSnow(snowState.hexes,delta);depositionClock.prime(coats.coverage.texels);hasCoverage=coats.progress>0;surfaceRevision++;
  if(delta>0)footprints.update(delta);else footprints.update(0);host.requestFrame();
 }
 // Retain copy resources: depth controls and local feather-melt should not
 // create/dispose a shader program, geometry and texture on every operation.
 const coatUploadTexture=new THREE.DataTexture(new Uint8Array(4),1,1);
 const coatUploadGeometry=new THREE.PlaneGeometry(2,2),coatUploadMaterial=snowMaterial('snowCopy',{depthTest:false,depthWrite:false,toneMapped:false,uniforms:{map:{value:coatUploadTexture}},vertexShader:'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',fragmentShader:'uniform sampler2D map;varying vec2 v;void main(){gl_FragColor=texture2D(map,v);}'}),coatUploadScene=new THREE.Scene();coatUploadScene.add(new THREE.Mesh(coatUploadGeometry,coatUploadMaterial));
 const coatUploadBase=coatUploadGeometry.attributes.position.array.slice();
 function uploadCoats(field){
  // A cropped field uses the same copy material and only covers its texels.
  const position=coatUploadGeometry.attributes.position,sx=field.width/target.width,sy=field.height/target.height;
  const ox=(2*(field.x||0)+field.width)/target.width-1,oy=(2*(field.y||0)+field.height)/target.height-1;
  for(let i=0;i<position.array.length;i+=3){position.array[i]=coatUploadBase[i]*sx+ox;position.array[i+1]=coatUploadBase[i+1]*sy+oy;}
  position.needsUpdate=true;
  if(coatUploadTexture.image.width!==field.width||coatUploadTexture.image.height!==field.height)coatUploadTexture.dispose();
  coatUploadTexture.image=field;coatUploadTexture.needsUpdate=true;
  const old=renderer.getRenderTarget();renderer.setRenderTarget(target);renderer.render(coatUploadScene,camera);renderer.setRenderTarget(old);
 }

 function fill(){surfaceRevision++;
  coats.fill();depositionClock.prime(coats.coverage.texels);snowState.accumulate(1,1);fillCorpseSnow(snowState.hexes);clearSnowFootprints();footprints.update(0,true);
  const vertices=[];for(const cell of snowState.hexes.values())for(const t of cell.triangles)for(const p of [t.a,t.b,t.c])vertices.push(p.x,p.y,0);
  meltGeometry.dispose();meltGeometry.setAttribute('position',new THREE.Float32BufferAttribute(vertices,3));meltMaterial.uniforms.amount.value=1;meltMaterial.uniforms.coatColor.value.set(1,1,1);
  const old=renderer.getRenderTarget();renderer.setRenderTarget(target);if(vertices.length)renderer.render(meltScene,camera);renderer.setRenderTarget(old);meltMaterial.uniforms.coatColor.value.set(0,0,0);maskWater();hasCoverage=vertices.length>0;
  host.requestFrame();
 }
 function drawDeposits(count){
  if(count){surfaceRevision++;
   geometry.setDrawRange(0,count);for(const [name,size] of [["position",3],["coat",2]]){const attribute=geometry.attributes[name];attribute.clearUpdateRanges();attribute.addUpdateRange(0,count*size);attribute.needsUpdate=true;}
   const old=renderer.getRenderTarget();renderer.setRenderTarget(target);renderer.render(scene,camera);renderer.setRenderTarget(old);if(coats.shoreLimited)maskWater();
   hasCoverage=true;perf.count('snowDepositPasses');perf.count('snowDepositedGrains',count);
  }

 }
 function acceptWorkerDeposits(now){
  const done=depositWorker.take(coats,depositEpoch);if(!done)return;
  if(!done.valid){if(done.job.epoch===depositEpoch){landed.unshift(...done.job.landed);workerMelts.unshift(...done.job.melts);}return;}
  const start=performance.now(),result=done.result,before=coats.progress;
  coats.applyDepositPatch(result.patch);batch.consume(result.count);
  for(const op of done.job.melts)if(op.type!=='feather')applyMelt(op.keys,op.amount,true);
  if(result.field){uploadCoats(result.field);surfaceRevision++;}
  landed.unshift(...result.remainingLanded);
  batch.positions.set(result.positions);batch.coats.set(result.layers);
  for(const p of result.warm)if(warmGrains.length<512&&now-(warmGrainTimes.get(p.hex)||-Infinity)>100){warmGrainTimes.set(p.hex,now);warmGrains.push({x:p.x,y:p.y,born:now});}
  footprints.update(depositionClock.advance(result.beforeDepositProgress??before,coats.progress,result.count));
  drawDeposits(result.count);depositWorker.stats.applyMs=performance.now()-start;
 }
 let accumulationClock=0,earnedSnow=0,corpseSnowSeconds=0;
 let particles=[],faces=[],last=0,credit=0,revision=-1,identity=null,ready=false;
 function clear(){depositEpoch++;workerMelts=[];heatStepper.clear();const state=host.getState();if(state){const prior=state.branchClock;state.branchClock={seconds:0,epoch:(prior?.epoch||0)+1};}warmGrains=[];warmGrainTimes.clear();clearSnowKickup();surfaceRevision++;depositionClock.clear();clearSnowFootprints();footprints.update(0,true);resetCorpseSnow();hasCoverage=false;const old=renderer.getRenderTarget(),color=renderer.getClearColor(new THREE.Color()),alpha=renderer.getClearAlpha();renderer.setRenderTarget(target);renderer.setClearColor(0,0);renderer.clear();renderer.setRenderTarget(old);renderer.setClearColor(color,alpha);particles=[];landed=[];batch.clear();depositWorker.stats.pendingGrains=0;coats.clear();credit=0;accumulationClock=0;earnedSnow=0;corpseSnowSeconds=0;snowState.clear();if(fullFaces)snowState.update(fullFaces);ready=true;}
 return {get branchClock(){const clock=host.getState()?.branchClock;return clock?{seconds:clock.seconds,epoch:clock.epoch}:undefined;},readState(request){return captureSnowResults(this,host.getState()||{},request);},setWaterSource(source){waterSource=source;waterMaskDirty=true;},sampleGround:(x,y)=>coats.sampleDepthWorld(x,y),get surfaceRevision(){return `${surfaceRevision}/${snowFootprintRevision()}/${snowShelterRevision()}`;},texture:target.texture,texelSize,footprintTexture:footprints.texture,hasTracksForHex:key=>footprints.hasHex(key),bounds,hexes:snowState.hexes,get hasCoverage(){return hasCoverage;},get coatCoverage(){return coats.coverage;},get coatProgress(){return coats.progress;},get hasDepth(){return coats.hasDepth;},
 scene(id,extent){if(id!==identity){identity=id;clearCorpseDepressions();resetCorpseSnow(true);fullFaces=null;coatGroundReady=false;pendingMelt=[];pendingFeather=[];heat=[];if(extent)bounds.fromArray(extent);
  const width=Math.min(4096,Math.max(512,Math.ceil(bounds.z/256)*512)),height=Math.min(4096,Math.max(512,Math.ceil(bounds.w/256)*512));
  if(target.width!==width||target.height!==height)target.setSize(width,height);texelSize.set(1/width,1/height);footprints.resize(width,height);clear();}},
 setGround(source){if(fullFaces!==source){fullFaces=source;snowState.update(source);coats.configure(bounds.toArray(),target.width,target.height,snowState.hexes);setFootprintCells(snowState.hexes,(x,y)=>snowDepthMetres(coats.sampleDepthWorld(x,y)));coatGroundReady=true;waterMaskDirty=true;}},
 setHeat(source){heat=source;},
 featherMelt(cells,radius,squash){pendingFeather.push({keys:cells.map(c=>`${c.x},${c.y}`),radius,squash});},
 melt(cells,amount=1){pendingMelt.push({keys:cells.map(c=>`${c.x},${c.y}`),amount});},
 begin(){faces=[];if(!ready)clear();syncWater();syncExposure();},
 collect(surfaces){for(const f of surfaces)if(f.snowEligible>0&&f.points.length>=3)faces.push(f);},
 end(view){const state=host.getState()||{},now=host.now(),elapsed=last?Math.max(0,(now-last)/1000):0,dt=Math.min(.25,elapsed);last=now;
 if(revision!==state.revision){revision=state.revision;clear();host.requestFrame();}
 if(!fullFaces){snowState.update(faces);if(!coatGroundReady&&faces.length){coats.configure(bounds.toArray(),target.width,target.height,snowState.hexes);setFootprintCells(snowState.hexes,(x,y)=>snowDepthMetres(coats.sampleDepthWorld(x,y)));coatGroundReady=true;waterMaskDirty=true;}}
 syncWater();syncExposure();
 perf.measure('snowWorkerApply',()=>acceptWorkerDeposits(now));
 if(!depositWorker.available&&workerMelts.length){const requests=workerMelts;workerMelts=[];for(const op of requests){if(op.type==='feather'){uploadCoats(coats.featherMelt(op.keys,op.radius,op.squash));surfaceRevision++;}else applyMelt(op.keys,op.amount);}}
 // Apply earlier worker work before acknowledging a later manual edit.
 const blocked=depositWorker.busy||workerMelts.length>0;
 if(!blocked){
 if(coatGroundReady&&state.depthAdjustments?.length){for(const inches of state.depthAdjustments)adjustDepth(inches);state.depthAdjustments=[];}
 if(state.fillRequested&&coatGroundReady){fill();state.fillRequested=false;}
 const packet=pendingSnowCommands(state);
 if(packet){
  if(commandSession!==packet.session){commandSession=packet.session;commandReceiver.reset(packet.session,packet.after);}
  const applied=commandReceiver.apply(packet,{depth:adjustDepth,fill,clear:()=>{clear();host.requestFrame();}},{groundReady:coatGroundReady});
  acknowledgeSnowCommands(state,packet.session,applied);
 }
 }
 if(!state.paused){credit+=dt*snowfallParticleRate(state.intensity,state.showFlakes!==false);while(credit>=1&&faces.length&&particles.length<SNOW_PARTICLE_LIMIT){credit--;const landing=snowState.spawn();if(!landing)break;particles.push({...landing,h:100+Math.random()*100,phase:Math.random()*6.28});}
 credit=Math.min(credit,100);
 particles=particles.filter(p=>{p.h-=dt*65;if(p.h>0)return true;landed.push({x:p.x,y:p.y,hex:p.hex});return false;});
 earnedSnow+=dt*(state.intensity||0)/60;
 if(!host.isHidden()){state.branchClock??={seconds:0,epoch:0};state.branchClock.seconds+=dt*Math.max(0,state.intensity||0);}

 if(state.intensity>0&&!host.isHidden())corpseSnowSeconds+=corpseSnowElapsed(elapsed,state.intensity);

 }
 const controlsWaiting=!!(state.depthAdjustments?.length||state.fillRequested||pendingSnowCommands(state));
 if(!controlsWaiting){
  for(const request of pendingMelt)melt(request.keys,request.amount);pendingMelt=[];
  for(const request of pendingFeather){if(depositWorker.available)workerMelts.push({type:'feather',...request});else{uploadCoats(coats.featherMelt(request.keys,request.radius,request.squash));surfaceRevision++;}}pendingFeather=[];
  if(!pendingFeather.length)heatStepper.step(heat,now/1000,melt);
 }
 accumulationClock+=dt;
 // Smaller retained batches spread deposition work across presentation frames.
 if(accumulationClock>=.05){
  accumulationClock%=.05;snowState.accumulate(1,earnedSnow);
  const texelArea=bounds.z*bounds.w/(target.width*target.height);
  batch.add(earnedSnow,snowState.area,texelArea);earnedSnow=0;
  const previousGroundProgress=coats.progress;
  const hot=new Set(heat.flatMap(source=>source.keys));
  if(!depositWorker.available){
  const count=batch.take(random=>snowState.spawn(random),landed,Math.random,(point,random)=>{
   if(hot.has(point.hex)&&warmGrains.length<512&&now-(warmGrainTimes.get(point.hex)||-Infinity)>100){warmGrainTimes.set(point.hex,now);warmGrains.push({x:point.x,y:point.y,born:now});}
   if(hot.has(point.hex))return {...point,size:1,layer:-1};
   return coats.deposit(hot.size?{...point,landed:true}:point,random);
  });
  // Ground refills tracks; each corpse accumulates on its own elapsed snowfall clock.
  const deposited=depositionClock.advance(previousGroundProgress,coats.progress,count);
  footprints.update(deposited);
  drawDeposits(count);
  }
  advanceCorpseSnow(snowState.hexes,corpseSnowSeconds);corpseSnowSeconds=0;
  perf.count('snowDepositBacklog',Math.floor(batch.pending));depositWorker.stats.pendingGrains=Math.floor(batch.pending);
  // Let new grains remain briefly; continuous heat melts them over subsequent frames.
  if(landed.length>4096)landed.splice(0,landed.length-4096);
  if(![...snowState.hexes.values()].some(cell=>cell.amount>0))hasCoverage=false;
 }

 if(depositWorker.available&&!depositWorker.busy){
  const wanted=controlsWaiting||pendingFeather.length?0:batch.wanted;
  if(wanted||workerMelts.length){const pending=landed.splice(Math.max(0,landed.length-wanted)),melts=workerMelts;workerMelts=[];depositWorker.submit(coats,snowState.hexes,wanted,pending,heat.flatMap(source=>source.keys),depositEpoch,melts);}
 }
 footprints.update(0);
 const coverage=coats.coverage;perf.count('snowFirstCoveragePermille',Math.round(coverage.first*1000));perf.count('snowSecondCoveragePermille',Math.round(coverage.second*1000));perf.count('snowDepthCoveragePermille',Math.round(coverage.depth*1000));
 state.activeCount=particles.length;
 const [a,b,c,d,tx,ty]=view.matrix,u=flakesMaterial.uniforms;u.view.value.set(a,c,tx,b,d,ty,0,0,1);u.anchor.value.set(view.anchor.x,view.anchor.y);u.zoom.value=view.zoom;u.size.value.set(view.width,view.height);
 const visible=state.showFlakes===false?[]:particles,kicks=updateSnowKickup(dt);visible.forEach((p,i)=>{flakePositions[i*3]=p.x+Math.sin(p.h*.03+p.phase)*Math.min(6,p.h*.15);flakePositions[i*3+1]=p.y;flakePositions[i*3+2]=p.h;});kicks.forEach((p,i)=>{const n=(i+visible.length)*3;flakePositions[n]=p.x;flakePositions[n+1]=p.y;flakePositions[n+2]=p.h;});warmGrains=warmGrains.filter(p=>now-p.born<1200);state.warmGrainCount=warmGrains.length;steamStages.fill(0,0,visible.length+kicks.length+warmGrains.length);
 warmGrains.forEach((p,i)=>{const n=visible.length+kicks.length+i,t=Math.max(0,(now-p.born-350)/850);flakePositions[n*3]=p.x+Math.sin(t*4+p.x)*t*2;flakePositions[n*3+1]=p.y;flakePositions[n*3+2]=t*12;steamStages[n]=t;});flakesGeometry.attributes.steamStage.needsUpdate=true;
 const count=visible.length+kicks.length+warmGrains.length;flakesGeometry.setDrawRange(0,count);flakesGeometry.attributes.position.needsUpdate=true;if(count)renderer.render(flakeScene,camera);if(kicks.length||warmGrains.length)host.requestFrame();
 },dispose(){depositWorker.dispose();coatUploadTexture.dispose();coatUploadGeometry.dispose();coatUploadMaterial.dispose();waterMask.dispose();waterGeometry.dispose();waterMaterial.dispose();atlas.dispose();footprints.dispose();meltGeometry.dispose();meltMaterial.dispose();target.dispose();geometry.dispose();material.dispose();flakesGeometry.dispose();flakesMaterial.dispose();}};
}


