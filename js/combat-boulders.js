// Persistent boulder state and AI/action owner. Uses the existing combat scheduler.
let combatBoulderAssets=null,combatBoulderRules=null;
async function prepareCombatBoulders(){combatBoulderRules??=await import('./combat-boulder-rules.mjs');combatBoulderAssets??=await (await import('./combat-boulder-render.mjs')).createCombatBoulders();}
function initializeCombatBoulders(){
 game.boulders=[];game.boulderRevision=0;combatGpu?.resetBoulderGround?.();
 if(game.session.source!=='combat-test'||game.condition!=='grass')return;
 const sites=[];for(let x=MAP_MIN_X;x<=MAP_MAX_X;x++)for(let y=MAP_MIN_Y;y<=MAP_MAX_Y;y++){
 const p={x,y},w=worldPointForHex(x,y);
 if(!inside(x,y)||isWall(x,y)||isFirBlockedHex(x,y)||allUnits().some(u=>hexDistance(p,u)<2)||isIndoorWorldPoint(w)||combatGpu?.streamSample?.(w.x,w.y)?.depth>.02||combatSceneTerrain?.walkableHex&&!combatSceneTerrain.walkableHex(x,y))continue;
 sites.push(p);
 }
 sites.sort((a,b)=>terrainRand(a.x,a.y,773)-terrainRand(b.x,b.y,773));
 for(const p of sites){if(game.boulders.length>=12)break;if(game.boulders.some(r=>hexDistance(r,p)<3))continue;game.boulders.push({...p,id:'boulder-'+game.boulders.length,variant:game.boulders.length%5,state:'ground',buried:true,spin:0});}
}
function boulderTune(key,fallback){const n=Number(game?.boulderTuning?.[key]);return Number.isFinite(n)?n:fallback;}
function boulderCue(kind){game?.boulderLabCue?.(kind);}
function combatBoulderBlocks(x,y){return (game?.boulders||[]).some(r=>r.state==='ground'&&r.x===x&&r.y===y);}
function boulderRevision(){game.boulderRevision=(game.boulderRevision||0)+1;game.treeFallRevision=(game.treeFallRevision||0)+1;combatReachableMovement.cache=null;}
function boulderDent(a,b=a){const p=worldPointForHex(a.x,a.y),q=worldPointForHex(b.x,b.y);combatGpu?.stampBoulderGround?.(p,q,.65*(HEX_W/3.048)/(128/3),.12,a.buried?combatBoulderAssets.profile(a.variant,(HEX_W/3.048)/(128/3)):null);}
function boulderOccupants(cell,source){return allUnits().filter(u=>u!==source&&u.alive&&!u.fled&&occupiedHexes(u).some(p=>p.x===cell.x&&p.y===cell.y));}
function damageByBoulder(source,target,rolled,save){
 const roll=save?d(20):null,saved=save&&roll>=breathSaveTargetForUnit(target),damage=save?combatBoulderRules.boulderSaveDamage(rolled,saved):rolled;
 log(target.name+(save?' saves vs. breath '+roll+' / '+breathSaveTargetForUnit(target)+(saved?' — avoids the boulder.':' — fails.'): ' is hit by the boulder.')+' '+damage+' damage.','system');
 if(!damage)return;window.AdventurePartyCombatResults?.physicalHit?.(source,target,damage);target.hp=Math.max(0,target.hp-damage);onUnitDamaged(target,damage);flashAttack(source,target,true);
 if(target.hp<=0){target.alive=false;playAgonySound(target);playDeathSound(target);triggerDeathFx(target);markEnemyNeutralized(target);}
 updateUi();
}
async function boulderFrames(session,seconds,update){
 const start=performance.now(),duration=combatEffectDuration(seconds*1000);
 while(game===session&&!game.over){const t=Math.min(1,(performance.now()-start)/duration);update(t);await presentCombatFrame();if(t>=1)return true;await new Promise(resolve=>requestCombatAnimationTick(resolve));}return false;
}
async function boulderPickup(unit,rock,session){
 const seconds=unit.treeActionDurations?.PickUp_Kneeling||globalThis.adventurePartyTreeHaulerDurations?.PickUp_Kneeling;
 if(!seconds)throw Error('Boulder pickup animation unavailable');
 const speed=boulderTune('pickupSpeed',.5),scaled=seconds*.5/speed,contact=boulderTune('contact',.5);
 const ground=rock.physicsGround||rock;rock.pickupOrigin={cell:{x:ground.x,y:ground.y},x:(ground.x-unit.x+(ground.y-unit.y)*.5)*3.048,z:(ground.y-unit.y)*Math.sqrt(3)/2*3.048,buried:!!rock.buried,pose:rock.physicsPose?structuredClone(rock.physicsPose):null};rock.gripBlend=0;
 faceEntityToward(unit,rock);setUnitActionBanner(unit,'Picking up boulder');let attached=false;
 unit.treeInteraction={name:'PickUp_Kneeling',started:performance.now(),duration:combatEffectDuration(scaled*1000),seconds};
 try{await boulderFrames(session,scaled,t=>{session.boulderLabProgress?.('Pickup',t);if(t>=contact&&!attached){attached=true;boulderDent(rock);rock.buried=false;rock.state='held';unit.carriedBoulder=rock;boulderRevision();}if(attached)rock.gripBlend=Math.min(1,(t-contact)/.15);});}
 finally{delete unit.treeInteraction;unit.boulderPickupFinishedAt=performance.now();}
 await boulderFrames(session,.25,()=>{});
}
async function throwCombatBoulder(unit,target,rock,session){
 const run=window.AdventurePartyCombatResults?.physical;
 return run?run(resolveCombatBoulderThrow,unit,target,rock,session):resolveCombatBoulderThrow(unit,target,rock,session);
}
async function resolveCombatBoulderThrow(unit,target,rock,session){
 const range=combatBoulderRules.boulderRange(unitDistance(unit,target));if(range.band==='OUT')return false;
 const raw=d(20),bonus=(unit.missileAttackBonus||0)+dexterityAdjustments(unit.stats?.dex??10).missile+range.penalty+attackEffectModifier(unit,target,'missile');
 const hit=raw===20||(raw!==1&&raw+bonus>=unit.thaco-effectiveArmorClassForAttack(unit,target,'large-missile')),rolled=d(8)+d(8);
 const impact=hit?{x:target.x,y:target.y}:combatBoulderRules.boulderScatter(target,HEX_DIRS,p=>inside(p.x,p.y)&&!isWall(p.x,p.y));
 const origin={x:unit.x,y:unit.y},seconds=unit.treeActionDurations?.Boulder_Throw||globalThis.adventurePartyTreeHaulerDurations?.Boulder_Throw;
 if(!seconds)throw Error('Boulder throw animation unavailable');
 const scaled=seconds*.5/boulderTune('throwSpeed',.5),release=boulderTune('release',.43);
 // Frame the whole missile path, including its possible two-hex ground roll.
 await focusRangedAttacker(unit,180,combatBoulderRules.boulderRollCells(origin,impact,HEX_DIRS).at(-1)||impact);
 if(game!==session||game.over||!unit.alive)return {hit:false,interrupted:true};
 faceEntityToward(unit,impact);breakInvisibility(unit,'throwing a boulder');setUnitActionBanner(unit,'Throwing boulder');
 log(unit.name+' throws: '+range.band+' ('+range.penalty+'), roll '+raw+' '+(hit?'hit':'miss')+'; 2d8 = '+rolled+'.','system');
 unit.treeInteraction={name:'Boulder_Throw',started:performance.now(),duration:combatEffectDuration(scaled*1000),seconds};
 try{
 if(!await boulderFrames(session,scaled*release,t=>session.boulderLabProgress?.('Throw',t*release)))return false;
 if(session.boulderPhysicsThrow)return await session.boulderPhysicsThrow(unit,impact,rock);
 boulderCue('flight');delete unit.carriedBoulder;rock.state='flight';const pose=rock.releasePose,p=pose?.p;
 rock.from=p?{x:origin.x+p[0]/3.048-p[2]/(Math.sqrt(3)*3.048),y:origin.y+p[2]/(Math.sqrt(3)/2*3.048)}:{...origin};
 rock.flightStartHeight=p?.[1];rock.flightStartRotation=pose?.q;rock.to=impact;rock.progress=0;boulderRevision();
 if(!await boulderFrames(session,boulderTune('flightSeconds',3)/2,t=>{rock.progress=t;session.boulderLabProgress?.('Flight',t);}))return false;
 if(game!==session||game.over)return false;
 await focusRangedMissTarget(impact);
 if(game!==session||game.over)return {hit:false,interrupted:true};
 if(!hit){playMissSound();flashAttack(unit,target,false);}
 else playRockImpactSound();
 boulderCue('impact');rock.x=impact.x;rock.y=impact.y;rock.state='rolling';rock.from=impact;rock.to=impact;rock.progress=1;rock.impactAt=performance.now();boulderDent(impact);
 const occupants=boulderOccupants(impact,unit);for(const victim of occupants)damageByBoulder(unit,victim,rolled,!hit||victim!==target);
 let stopped=occupants.length>0||isFirBlockedHex(impact.x,impact.y);let previous=impact;
 if(!stopped)for(const cell of combatBoulderRules.boulderRollCells(origin,impact,HEX_DIRS)){
 if(!inside(cell.x,cell.y)||isWall(cell.x,cell.y)||isFirBlockedHex(cell.x,cell.y)||architecturalWallBlocksWorldLine(worldPointForHex(previous.x,previous.y),worldPointForHex(cell.x,cell.y),'movement'))break;
 rock.from=previous;rock.to=cell;rock.progress=0;const segmentSpin=rock.spin;
 if(!await boulderFrames(session,.7,t=>{rock.progress=t;rock.spin=segmentSpin+t*Math.PI*2;}))return false;
 boulderDent(previous,cell);rock.x=cell.x;rock.y=cell.y;previous=cell;
 const victims=boulderOccupants(cell,unit);for(const victim of victims)damageByBoulder(unit,victim,rolled,true);if(victims.length)break;
 }
 const spin=rock.spin;rock.state='settling';await boulderFrames(session,.7,t=>{rock.spin=spin*(1-t)*(1-t);});
 rock.state='ground';rock.from=null;rock.to=null;rock.progress=0;boulderRevision();return {hit,impact:{...impact},landing:{x:rock.x,y:rock.y}};
 }finally{delete unit.treeInteraction;delete unit.carriedBoulder;if(game===session&&rock.state!=='ground'){rock.state='ground';rock.from=null;rock.to=null;boulderRevision();}}
}
async function giantBoulderTurn(unit){
 if(!unit.treeHauler||unit.repositoryMobId!=='hill-giant'||unit.carriedTreeLog)return false;
 const session=game,ai=unit.treeHauler;
 if(!unit.carriedBoulder){
 if(ai.stage!=='seek')return false;
 const rocks=(game.boulders||[]).filter(r=>r.state==='ground'&&!r.reservedBy);
 const trees=(game.testTrees||[]).filter(t=>!treeFallFor(t));
 const nearestTree=Math.min(...trees.map(t=>hexDistance(unit,t)));
 rocks.sort((a,b)=>hexDistance(unit,a)-hexDistance(unit,b));
 let rock,path;for(const candidate of rocks){if(hexDistance(unit,candidate)>nearestTree)break;const candidatePath=searchRotatingFootprintPath(unit,unit,{goal:p=>hexDistance(p,candidate)===1});if(candidatePath.value){rock=candidate;path=candidatePath;break;}}if(!rock)return false;
 rock.reservedBy=unit.id;
 try{setUnitActionBanner(unit,'Seeking boulder');await animateMobAlongPath(unit,path.path,unit.move);if(treeHaulerCurrent(unit,session)&&hexDistance(unit,rock)===1)await boulderPickup(unit,rock,session);}
 finally{delete rock.reservedBy;if(treeHaulerCurrent(unit,session))endTurn();}return true;
 }
 try{
 let target=hostileCombatantsFor(unit).filter(t=>unitVisibleToObserver(unit,t)).sort((a,b)=>unitDistance(unit,a)-unitDistance(unit,b))[0];
 if(!target)return true;
 if(unitDistance(unit,target)>10||projectilePathBlocked(unit,target)){
 const path=searchRotatingFootprintPath(unit,unit,{goal:p=>hexDistance(p,target)<=10&&!projectilePathBlocked(p,target)});
 if(path.value)await animateMobAlongPath(unit,path.path,unit.move);
 }
 if(treeHaulerCurrent(unit,session)&&unitDistance(unit,target)<=10&&!projectilePathBlocked(unit,target))await throwCombatBoulder(unit,target,unit.carriedBoulder,session);
 }finally{if(treeHaulerCurrent(unit,session))endTurn();}return true;
}
function updateCombatBoulderCarriers(){for(const u of allUnits()){const r=u.carriedBoulder;if(r&&(!u.alive||u.fled)){delete u.carriedBoulder;r.state='ground';r.x=u.x;r.y=u.y;r.buried=false;boulderRevision();}}}
globalThis.adventurePartyBoulderReleasePosition=(unit,screen,height)=>{
 const ground=battlefieldWorldAtScreen({x:screen.x,y:screen.y+height*(HEX_W/3.048)*.823});
 const origin=worldPointForHex(unit.x,unit.y);
 return {x:(ground.x-origin.x)*3.048/HEX_W,y:height,z:(ground.y-origin.y)*Math.sqrt(3)/2*3.048/HEX_ROW};
};
globalThis.adventurePartyBoulderPickupScreen=(origin,height)=>{const c=hexCenter(origin.cell.x,origin.cell.y);return {x:c.x,y:c.y-height*(HEX_W/3.048)*.823};};
let boulderLabRangeCache=null;
function queueBoulderLabRange(actors){
 const unit=game.boulderLabRangeUnit;if(!unit)return;
 const footprint=occupiedHexesAt(unit,unit.x,unit.y),key=footprint.map(p=>p.x+','+p.y).sort().join(';');
 if(boulderLabRangeCache?.key!==key){
  const edges=new Map(),offsets=[[0,-HEX_H/2],[HEX_W/2,-HEX_H/4],[HEX_W/2,HEX_H/4],[0,HEX_H/2],[-HEX_W/2,HEX_H/4],[-HEX_W/2,-HEX_H/4]];
  const xs=footprint.map(p=>p.x),ys=footprint.map(p=>p.y);
  for(let x=Math.min(...xs)-10;x<=Math.max(...xs)+10;x++)for(let y=Math.min(...ys)-10;y<=Math.max(...ys)+10;y++){
   if(!footprint.some(p=>hexDistance(p,{x,y})<=10))continue;
   const c=worldPointForHex(x,y),v=offsets.map(([dx,dy])=>({x:c.x+dx,y:c.y+dy}));
   for(let i=0;i<6;i++){const a=v[i],b=v[(i+1)%6],k=[a.x+','+a.y,b.x+','+b.y].sort().join('|');if(edges.has(k))edges.delete(k);else edges.set(k,[a,b]);}
  }
  boulderLabRangeCache={key,edges:[...edges.values()]};
 }
 actors.push({sortY:-Infinity,sortX:0,fn:()=>{ctx.save();ctx.strokeStyle='#6fe5eb';ctx.lineWidth=2;ctx.beginPath();for(const [a,b]of boulderLabRangeCache.edges){const p=screenPointForWorld(a),q=screenPointForWorld(b);ctx.moveTo(p.x,p.y);ctx.lineTo(q.x,q.y);}ctx.stroke();ctx.restore();}});
}
function queueCombatBoulders(actors){
 queueBoulderLabRange(actors);
 if(game.boulderLabObstacle){const o=game.boulderLabObstacle,c=hexCenter(o.x,o.y);actors.push({sortY:c.y,sortX:c.x,gpuScenery:true,fn:()=>combatBoulderAssets.draw(combatGpu,o,c,HEX_W/3.048,battlefieldRotation,{ambient:combatRenderAmbientAtHex(o)})});}
 if(game.boulderLabTarget){const c=hexCenter(game.boulderLabTarget.x,game.boulderLabTarget.y);actors.push({sortY:c.y,sortX:c.x,fn:()=>{ctx.save();ctx.strokeStyle='#ffb75c';ctx.lineWidth=3;ctx.beginPath();ctx.ellipse(c.x,c.y,22,11,0,0,Math.PI*2);ctx.moveTo(c.x-28,c.y);ctx.lineTo(c.x+28,c.y);ctx.moveTo(c.x,c.y-15);ctx.lineTo(c.x,c.y+15);ctx.stroke();ctx.restore();}});}

 for(const r of game.boulders||[]){
 if(r.state==='held')continue;const t=r.progress||0,cell=r.from&&r.to?{x:r.from.x+(r.to.x-r.from.x)*t,y:r.from.y+(r.to.y-r.from.y)*t}:((r.state==='ground'&&r.physicsGround)||r);
 const h=roundedMovementHex(cell);if(!isHexVisibleToFriendlyParty(h.x,h.y))continue;
 const c=hexCenter(cell.x,cell.y);actors.push({sortY:c.y,sortX:c.x,gpuScenery:true,fn:()=>combatBoulderAssets.draw(combatGpu,r,c,HEX_W/3.048,battlefieldRotation,{ambient:combatRenderAmbientAtHex(cell)})});
 }
}


