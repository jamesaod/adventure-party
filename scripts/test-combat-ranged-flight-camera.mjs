import assert from 'node:assert/strict';import vm from 'node:vm';import fs from 'node:fs';
const source=fs.readFileSync('js/combat-effect-animation.js','utf8');
for(const plannedHit of [false,true])for(const framing of [false,true])for(const kind of ['arrow','sling']){
 let now=0;const durations=[],samples=[],c={rangedFramingEnabled:framing,rangedCameraGeneration:0,rangedCameraReturn:null,battlefieldZoom:1,game:{},camera:{x:0,y:0},performance:{now:()=>now},combatEffectDuration:n=>{durations.push(n);return n;},playBowReleaseSound:()=>({stop(){}}),playBowImpactSound(){},projectileFx:null};
 c.hexCenter=(x,y)=>({x:(x-c.camera.x)*40,y:(y-c.camera.y)*20});c.slingLaunchPoint=u=>c.hexCenter(u.x,u.y);c.slingImpactPoint=u=>c.hexCenter(u.x,u.y);c.slingMissEndpoint=c.slingImpactPoint;c.arrowMissEndpoint=c.slingImpactPoint;
 c.presentCombatFrame=async()=>{if(c.projectileFx)samples.push({camera:c.camera.x,start:c.projectileFx.start.x,end:c.projectileFx.end.x,t:c.projectileFx.t});now+=10;};Object.assign(c,{HEX_W:40,HEX_ROW:20,TACTICAL_FEET_PER_HEX:10,worldPointForHex:(x,y)=>({x:x*40,y:y*20}),battlefieldProjectVector:p=>p});vm.createContext(c);vm.runInContext(source,c);
 const plan=plannedHit&&kind==='arrow'?{point:{x:406,y:-28},token:'chosen-surface'}:null;if(plan)c.adventurePartyDirectUnits={prepareArrowImpact:()=>plan};
 const attacker={id:'a',x:0,y:0},target={id:'b',x:10,y:0};const expectedFlight=plan?c.missileFlightPlan(attacker,target,{x:0,y:-c.missileHeightFeet(attacker)*c.missilePixelsPerFoot()},plan.point,c.missileHeightFeet(target),'arrow').seconds*1000:null;const result=await c[kind==='arrow'?'animateArrowProjectile':'animateSlingProjectile'](attacker,target,true);
 if(plan)assert.strictEqual(result.impact.planned,plan,'Flight preserves the selected surface for attachment');
 assert.equal(durations.length,0,'Physical flights bypass cinematic duration scaling');assert(Math.abs(now-(expectedFlight??(kind==='arrow'?445:627)))<35,'Camera framing does not change physical travel time '+JSON.stringify({plannedHit,framing,kind,now}));
 assert.equal(samples[0].camera,0,'launch remains at attacker');assert.equal(c.battlefieldZoom,1,'handoff never changes zoom');
 if(!framing){assert(samples.some(s=>s.camera>0&&s.camera<10),'smooth intermediate positions');assert.equal(samples.at(-1).camera,10);assert.equal(samples.at(-1).end,plan?6:0,'incoming shot stays aligned to target');assert(samples.some(s=>s.camera===10&&s.t<1),'camera arrives before impact');assert.equal(c.rangedCameraReturn.actor,'a');}else{assert(samples.every(s=>s.camera===0));assert.equal(c.rangedCameraReturn,null);}
}
console.log('PASS arrow/sling launch, smooth handoff, incoming-flight window, projection alignment, zoom preservation and framing-on bypass');
