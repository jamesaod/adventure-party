// Production renderer benchmark. Runs in disposable browser contexts; never saves game state.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright');
const output=path.resolve(process.argv[2]||'combat-graphics-baseline.json');
const cases=['forest','melee','snow','water','effects'];
const seed=238457,frames=90,warmup=45,repeats=2;
const forestFixture=JSON.parse(fs.readFileSync(path.join(__dirname,'combat-graphics-forest.json'),'utf8'));
const repo=path.resolve(process.env.GAME_REPO_ROOT||path.join(__dirname,'..'));
function sourceFingerprint(){const files=['index.html',...fs.readdirSync(path.join(repo,'js')).filter(n=>/\.(?:mjs|js)$/.test(n)).sort().map(n=>'js/'+n)];const hash=crypto.createHash('sha256');for(const file of files)hash.update(file).update(fs.readFileSync(path.join(repo,file)));return {sha256:hash.digest('hex'),files:files.length};}
const summarize=rows=>{const keys=new Set(rows.flatMap(Object.keys));return Object.fromEntries([...keys].map(k=>{const values=rows.map(r=>r[k]??0).sort((a,b)=>a-b);return [k,{mean:values.reduce((a,b)=>a+b,0)/values.length,median:values[Math.floor(values.length*.5)],p95:values[Math.ceil(values.length*.95)-1],max:values.at(-1)}];}));};
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.BROWSER_EXECUTABLE||undefined,headless:true});
 const report={schema:'adventure-party.combat-graphics-benchmark',version:1,createdAt:new Date().toISOString(),source:sourceFingerprint(),seed,frames,warmup,repeats,viewport:{width:1600,height:1000},deviceScaleFactor:1,browser:browser.version(),headless:true,scenarios:[],notes:['Presentation benchmark; held turns, no AI/damage simulation.','CPU phases overlap; do not sum them. Frame intervals include scheduling.','GPU query history resets per phase; trailing unready queries are excluded. Timings are sampled passes, not whole-frame GPU time.','Target/cache byte estimates cover reported pools only, not total VRAM.','Animation clocks remain real time; seeded layouts and frame-indexed camera/attack phases are fixed, not bitwise deterministic weather.']};
 const save=()=>{fs.mkdirSync(path.dirname(output),{recursive:true});fs.writeFileSync(output,JSON.stringify(report,null,2));};
 report.harnessSha256=crypto.createHash('sha256').update(fs.readFileSync(__filename)).update(JSON.stringify(forestFixture)).digest('hex');
 try{
  const session=await browser.newBrowserCDPSession();const info=await session.send('SystemInfo.getInfo');report.gpu=info.gpu;await session.detach();
  for(const name of cases){
   console.log('Starting '+name);
   const context=await browser.newContext({viewport:report.viewport,deviceScaleFactor:1,reducedMotion:'no-preference'}),page=await context.newPage();
   page.setDefaultTimeout(120000);
   const errors=[],assetMisses=[];page.on('pageerror',e=>errors.push(e.message));page.on('response',r=>{if(r.status()>=400)assetMisses.push({status:r.status(),url:r.url()});});
   await page.addInitScript(({seed})=>{let state=seed;Math.random=()=>{state=(state+0x6D2B79F5)|0;let t=state;t=Math.imul(t^(t>>>15),t|1);t^=t+Math.imul(t^(t>>>7),t|61);return ((t^(t>>>14))>>>0)/4294967296;};},{seed});
   try{
    await page.goto(new URL('index.html?terrainLab=1',process.env.GAME_BASE_URL||'http://127.0.0.1:8276/').href);
    await page.waitForFunction(()=>!!globalThis.adventurePartyGameStartup,null,{timeout:120000});await page.evaluate(()=>adventurePartyGameStartup.ready);
    await page.evaluate(async()=>{const m=await import('./js/terrain-lab-bridge.mjs?v=foliage-restored1');globalThis.benchmarkBridge=await m.openTerrainLab();});
    const setup=await page.evaluate(async({name,forestFixture})=>{
     await waitForCombatUnitRenders([game.player,...game.enemies,...game.allies]);
     const original=[game.player,...game.enemies,...game.allies],orc=original.find(u=>u.repositoryMobId==='orc-warrior'||u.id.includes('orc-warrior'));
     if(!orc)throw Error('Required Orc Warrior benchmark model missing');
     const preset=(await import('./js/terrain-lab-preset.mjs?v=foliage-restored1')).DEFAULTS;
     const settings={...preset,performance:false,hour:11,ambient:300,rain:name==='effects'?.7:0,cloudiness:name==='effects'?.5:0,wind:name==='effects'?.5:0,snow:0,snowPaused:true,streamEnabled:name==='water',flakes:false};benchmarkBridge.apply(settings);
     adventurePartySnow.intensity=0;adventurePartySnow.paused=true;adventurePartySnow.fillRequested=false;adventurePartySnow.depthAdjustments=name==='snow'?[6]:[];adventurePartySnow.revision++;
     if(name==='forest'){
      const prototypes=new Map(game.testTrees.map(t=>[t.tileIndex,t]));
      game.testTrees=forestFixture.map(t=>{const source=prototypes.get(t.tileIndex);if(!source)throw Error('Required tree variant unavailable: '+t.tileIndex);return {...source,...t};});
     }else game.testTrees=[];
     game.firDecorations=new Map(game.testTrees.map(t=>[key(t.x,t.y),t]));game.firBlockedHexes=new Set(game.firDecorations.keys());combatGpu.groundCover.invalidate();
     const count=name==='melee'?24:6;
     game.enemies=[];game.allies=Array.from({length:count},(_,i)=>({...orc,id:'benchmark-orc-'+i,controller:'player',faction:'player',x:(i%6)-2,y:Math.floor(i/6)+1,alive:true,hp:orc.maxHp||orc.hp,effects:[],walkPresentation:undefined,poseName:'ready',poseUntil:0}));
     game.active=game.player.id;game.over=false;combatAwaitingStart=true;combatOpeningSpeechDone=false;
     camera.x=0;camera.y=1;battlefieldRotation=0;battlefieldZoom=1;adventurePartyShowPerformance=false;
     await waitForCombatUnitRenders([game.player,...game.allies]);
     globalThis.benchmarkCase=name;
     globalThis.benchmarkStep=i=>{
      if(name==='melee')game.allies.forEach((u,j)=>{u.poseName='attack';u.poseUntil=performance.now()+10000;u.poseStartedAt=performance.now()-((i*16.6667+j*83)%900);});
      if(name==='effects')fireballExplosionFx={x:0,y:2,started:performance.now()-(500+(i%60)*12),duration:2200,radiusHexes:3};
     };
     const gl=canvas.getContext('webgl2'),debug=gl.getExtension('WEBGL_debug_renderer_info');
     return {name,units:allUnits().map(u=>({id:u.id,type:u.type,model:u.repositoryMobId,x:u.x,y:u.y})),trees:game.testTrees.map(t=>({x:t.x,y:t.y,tileIndex:t.tileIndex})),settings,snowDepthAdjustment:name==='snow'?6:0,canvas:{width:canvas.width,height:canvas.height},renderer:debug?gl.getParameter(debug.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),weather:getWeatherSnapshot(),stream:combatGpu.streamSample(0,0)};
    },{name,forestFixture});
    const result={name,setup,repeats:[],errors,assetMisses};report.scenarios.push(result);save();
    for(let repeat=0;repeat<repeats;repeat++){
     const run=await page.evaluate(async({frames,warmup})=>{
      camera.x=0;camera.y=1;
      for(let i=0;i<warmup;i++){benchmarkStep(i);await presentCombatFrame();}
      const phases={};
      const {createGpuPerformance}=await import('./js/combat-gpu-performance.mjs');
      for(const phase of ['stationary','pan']){
       // Only the isolated harness replaces diagnostics. Renderer methods keep
       // the same profiler object, now backed by a fresh phase-specific sampler.
       adventurePartyGpuPerformance.dispose();Object.assign(adventurePartyGpuPerformance,createGpuPerformance(canvas.getContext('webgl2')));
       const samples=[];
       for(let i=0;i<frames;i++){
        if(phase==='pan'){camera.x=Math.sin(i/(frames-1)*Math.PI*2)*1.5;camera.y=1+Math.cos(i/(frames-1)*Math.PI*2)*.7;}
        benchmarkStep(i);await presentCombatFrame();
        const snapshot=adventurePartyCombatPerformance.snapshot();samples.push({profile:{frame:snapshot.frame,cpuMs:snapshot.cpuMs,counters:snapshot.counters},stats:JSON.parse(canvas.dataset.gpuStats||'{}')});
       }
       let sampledSnowMax=0;for(const cell of visibleHexes()){const p=worldPointForHex(cell.x,cell.y);for(const dx of [-10,0,10])for(const dy of [-5,0,5])sampledSnowMax=Math.max(sampledSnowMax,...combatGpu.snowGroundSample(p.x+dx,p.y+dy));}
       phases[phase]={samples,gpu:adventurePartyGpuPerformance.snapshot(),diagnostics:combatGpu.diagnostics(),snow:combatGpu.snowCoatCoverage(),sampledSnowMax};
      }
      return phases;
     },{frames,warmup});
     for(const phase of Object.values(run)){if(phase.samples.some((s,i)=>i>0&&s.profile.frame<=phase.samples[i-1].profile.frame))throw Error('Duplicate/out-of-order frame samples');phase.cpu=summarize(phase.samples.map(s=>s.profile.cpuMs));phase.counters=summarize(phase.samples.map(s=>s.profile.counters));phase.render=summarize(phase.samples.map(s=>Object.fromEntries(Object.entries(s.stats).filter(([,v])=>typeof v==='number'))));}
     result.repeats.push(run);save();console.log(name+' repeat '+(repeat+1)+' CPU ms '+run.stationary.cpu.frameSubmission.mean.toFixed(2)+' / pan '+run.pan.cpu.frameSubmission.mean.toFixed(2));
    }
    if(errors.length)throw Error(name+' browser errors: '+errors.join('; '));
    const requiredMisses=assetMisses.filter(r=>!/\/assets\/(?:prepared-combat|combat-units)\/direct-v1-mob-appearance-v1-[a-f0-9]{8}\.json\.gz$/.test(new URL(r.url).pathname));
    if(requiredMisses.length)throw Error('Required resource failed: '+JSON.stringify(requiredMisses));
    if(name==='forest'&&setup.trees.length<30)throw Error('Forest fixture is not dense');
    if(name==='snow'&&result.repeats[0].stationary.sampledSnowMax<=0)throw Error('Snow fixture has no sampled snow');
    if(name!=='snow'&&result.repeats.some(r=>r.stationary.sampledSnowMax!==0||r.pan.sampledSnowMax!==0))throw Error('Dry fixture retained startup snow');
    if(name==='effects'&&!result.repeats.some(r=>r.stationary.gpu.times.Fireball>0)&&result.repeats.some(r=>r.stationary.gpu.supported))throw Error('Effects workload did not render');
   }finally{await context.close();}
  }
  report.sourceAfter=sourceFingerprint();if(report.source.sha256!==report.sourceAfter.sha256)throw Error('Runtime source changed during benchmark');report.complete=true;save();console.log('Saved '+output);
 }catch(error){report.failure=error.stack;save();throw error;}finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
