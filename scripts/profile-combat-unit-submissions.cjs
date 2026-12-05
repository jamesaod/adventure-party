const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE,headless:true});try{const page=await browser.newPage();await page.goto('http://127.0.0.1:8276/');await page.waitForFunction(()=>window.adventurePartyGameStartup&&!document.querySelector('#gameStartup'),{},{timeout:120000});await page.evaluate(async()=>{currentScreen='combat';combatScreen.classList.add('active');await startCombatSession({source:'combat-test',condition:'grass'});});
 const result=await page.evaluate(async()=>{
  const T=await import('./assets/vendor/three/three.module.min.js'),{directUnitFrame}=await import('./js/combat-direct-units.mjs'),{shadowGeometryFor}=await import('./js/combat-shadow-geometry.mjs');
  const assets=new Map(),original=adventurePartyDirectUnits.liveShadow;
  adventurePartyDirectUnits.liveShadow=function(image,entity,width){const frame=directUnitFrame(image);if(frame?.asset.workshopSample)assets.set(frame.asset.group,{frame,entity,width});return original.apply(this,arguments);};
  try{await presentCombatFrame();}finally{adventurePartyDirectUnits.liveShadow=original;}
  const byAttribute=new Map(),rows=[];
  for(const [root,{entity}]of assets){const meshes=[];root.traverse(o=>{if(!o.isMesh)return;const label=entity.name+' / '+(entity.weapon||'');byAttribute.set(o.geometry.attributes.position,label);byAttribute.set(shadowGeometryFor(o.geometry).attributes.position,label);meshes.push({name:o.name,visible:o.visible,skinned:!!o.isSkinnedMesh,parent:o.parent?.name,vertices:o.geometry.attributes.position.count,groups:o.geometry.groups,materials:[o.material].flat().map(m=>({name:m.name,type:m.type,uuid:m.uuid,transparent:m.transparent,alphaTest:m.alphaTest,side:m.side})),renderOrder:o.renderOrder});});rows.push({unit:entity.name,weapon:entity.weapon,meshes});}
  const counts={},hook=T.Mesh.prototype.onBeforeRender;let frames=0;
  T.Mesh.prototype.onBeforeRender=function(renderer,scene,camera,geometry,material,...rest){const owner=byAttribute.get(geometry.attributes.position);if(owner){const pass=material.uniforms?.casterModel?'shadow':scene.overrideMaterial?'outline':'body',k=owner+' / '+pass;counts[k]=(counts[k]||0)+1;}return hook.call(this,renderer,scene,camera,geometry,material,...rest);};
  try{for(let i=0;i<20;i++){const before=adventurePartyCombatPerformance.frame;await presentCombatFrame();frames+=adventurePartyCombatPerformance.frame-before;}}finally{T.Mesh.prototype.onBeforeRender=hook;}
  return {frames,drawsPerFrame:Object.fromEntries(Object.entries(counts).map(([k,v])=>[k,v/frames])),appearances:rows};
 });require('node:fs').writeFileSync('docs/unit-submissions-r496-before.json',JSON.stringify(result,null,2)+'\n');console.log(JSON.stringify(result,null,2));
 }finally{await browser.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
