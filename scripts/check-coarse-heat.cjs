const {chromium}=require(process.env.PLAYWRIGHT_MODULE);
(async()=>{const b=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});try{const p=await b.newPage();await p.route('**/heat-check',r=>r.fulfill({contentType:'text/html',body:'<html></html>'}));await p.goto('http://127.0.0.1:8276/heat-check');
console.log(await p.evaluate(async()=>{
 const T=await import('/assets/vendor/three/three.module.min.js'),{createSnowAccumulation}=await import('/js/combat-snow.mjs');
 const gpu=new T.WebGLRenderer();gpu.setSize(64,64);let clock=1000;Object.defineProperty(performance,'now',{value:()=>clock,configurable:true});
 globalThis.adventurePartySnow={intensity:0,revision:0};const snow=createSnowAccumulation(gpu);
 snow.scene('heat-check',[0,0,256,256]);
 const faces=Array.from({length:7},(_,i)=>({snowEligible:1,snowHex:i+',0',points:[{x:i*32,y:0},{x:(i+1)*32,y:0},{x:(i+1)*32,y:32},{x:i*32,y:32}]}));
 const view={matrix:[1,0,0,1,0,0],anchor:{x:0,y:0},zoom:1,width:64,height:64};
 snow.begin();snow.setGround(faces);snow.end(view);snow.setHeat([{keys:faces.map(f=>f.snowHex),rate:.4}]);
 let melts=0;const render=gpu.render.bind(gpu);gpu.render=(scene,camera)=>{if(scene.children.some(m=>m.material?.uniforms?.amount))melts++;return render(scene,camera);};
 for(let i=0;i<120;i++){clock+=1000/30;snow.begin();snow.end(view);}if(melts)throw Error('Dry ground still renders melt passes: '+melts);
 const dry=melts;globalThis.adventurePartySnow.fillRequested=true;clock+=34;snow.begin();snow.end(view);melts=0;
 let max=0;for(let i=0;i<120;i++){const before=melts;clock+=1000/30;snow.begin();snow.end(view);max=Math.max(max,melts-before);}
 if(max>1||melts===0||melts>35)throw Error('Heat budget failed '+JSON.stringify({max,melts}));
 snow.dispose();gpu.dispose();return {dryGroundMeltPasses:dry,snowMeltPassesIn120Frames:melts,maxMeltPassesPerFrame:max};
}));}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1});
