const {chromium}=require(process.env.PLAYWRIGHT_MODULE);
(async()=>{const b=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});try{const p=await b.newPage(),errors=[];p.on('pageerror',e=>errors.push(e.message));await p.route('**/heat-night-check',r=>r.fulfill({contentType:'text/html',body:'<script type="importmap">{"imports":{"three":"/assets/vendor/three/three.module.min.js"}}</script>'}));await p.goto('http://127.0.0.1:8276/heat-night-check');
console.log(await p.evaluate(async()=>{
 const T=await import('/assets/vendor/three/three.module.min.js'),{createCombatBoulders}=await import('/js/combat-boulder-render.mjs'),{solarState}=await import('/js/solar-clock.mjs');
 const boulders=await createCombatBoulders(),gpu=new T.WebGLRenderer({alpha:true,preserveDrawingBuffer:true});gpu.setSize(512,512);gpu.setClearColor(0,0);
 const host={treeScene(fn){fn(gpu,{zoom:1,anchor:{x:256,y:350},width:512,height:512});}};
 const values=[];for(const hour of [12,0]){boulders.draw(host,{variant:0,state:'ground'},{x:256,y:350},100,0,{solar:solarState(hour),ambient:100});
 const c=document.createElement('canvas');c.width=c.height=512;const ctx=c.getContext('2d');ctx.drawImage(gpu.domElement,0,0);const a=ctx.getImageData(0,0,512,512).data;let sum=0,n=0;for(let i=0;i<a.length;i+=4)if(a[i+3]>240){sum+=a[i]+a[i+1]+a[i+2];n+=3;}values.push(sum/n);}
 if(!(values[1]<values[0]*.5))throw Error('Boulder did not darken: '+values);gpu.dispose();return {day:values[0],night:values[1]};
}));if(errors.length)throw Error(errors.join('\n'));}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
