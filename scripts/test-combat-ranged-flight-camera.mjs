import assert from 'node:assert/strict';import vm from 'node:vm';import fs from 'node:fs';
const source=fs.readFileSync('js/combat-effect-animation.js','utf8');
for(const framing of [false,true])for(const kind of ['arrow','sling']){
 let now=0;const durations=[],samples=[],c={rangedFramingEnabled:framing,rangedCameraGeneration:0,rangedCameraReturn:null,battlefieldZoom:1,game:{},camera:{x:0,y:0},performance:{now:()=>now},combatEffectDuration:n=>{durations.push(n);return n;},playBowReleaseSound:()=>({stop(){}}),playBowImpactSound(){},projectileFx:null};
 c.hexCenter=(x,y)=>({x:(x-c.camera.x)*40,y:(y-c.camera.y)*20});c.slingLaunchPoint=u=>c.hexCenter(u.x,u.y);c.slingImpactPoint=u=>c.hexCenter(u.x,u.y);c.slingMissEndpoint=c.slingImpactPoint;c.arrowMissEndpoint=c.slingImpactPoint;
 c.presentCombatFrame=async()=>{if(c.projectileFx)samples.push({camera:c.camera.x,start:c.projectileFx.start.x,end:c.projectileFx.end.x,t:c.projectileFx.t});now+=10;};vm.createContext(c);vm.runInContext(source,c);
 const attacker={id:'a',x:0,y:0},target={id:'b',x:10,y:0};await c[kind==='arrow'?'animateArrowProjectile':'animateSlingProjectile'](attacker,target,true);
 assert.equal(durations.length,1);assert(durations[0]<=(kind==='arrow'?300:320),'Camera framing must not lengthen missile flight');
 assert.equal(samples[0].camera,0,'launch remains at attacker');assert.equal(c.battlefieldZoom,1,'handoff never changes zoom');
 if(!framing){assert(samples.some(s=>s.camera>0&&s.camera<10),'smooth intermediate positions');assert.equal(samples.at(-1).camera,10);assert.equal(samples.at(-1).end,0,'incoming shot stays aligned to target');assert(samples.some(s=>s.camera===10&&s.t<1),'camera arrives before impact');assert.equal(c.rangedCameraReturn.actor,'a');}else{assert(samples.every(s=>s.camera===0));assert.equal(c.rangedCameraReturn,null);}
}
console.log('PASS arrow/sling launch, smooth handoff, incoming-flight window, projection alignment, zoom preservation and framing-on bypass');
