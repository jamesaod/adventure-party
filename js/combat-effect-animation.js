// Physical units: feet and seconds. Lower-angle, drag-free ballistic solution.
function solveMissileFlight(distance,startHeight,endHeight,speed){
 const g=32.174,d=Math.max(.001,distance),dy=endHeight-startHeight,v2=speed*speed;
 const disc=v2*v2-g*(g*d*d+2*dy*v2);
 if(!Number.isFinite(disc)||disc<0)return null;
 // Rationalized low root avoids cancellation on short, level shots.
 const slope=(g*d*d+2*dy*v2)/(d*(v2+Math.sqrt(disc)));
 const angle=Math.atan(slope),seconds=d/(speed*Math.cos(angle));
 return {angle,seconds,distance:d,startHeight,endHeight,speed,gravity:g};
}
function missileSpeedFeet(unit,kind='arrow'){
 if(kind==='rock')return 160;
 return /crossbow|direct-fire/i.test([unit?.missileCatalogId,unit?.rangedWeapon,unit?.weaponPoseProfileId,unit?.equipment?.poseProfileId].join(' '))?400:225;
}
function missilePixelsPerFoot(){return (globalThis.AdventurePartyArrowVisual?.pixelsPerMetre||20)*.3048;}
function missileHeightFeet(unit){return Math.max(.5,(unit?.heightInches||72)/12*.75);}
function missileDistanceFeet(from,to){
 const a=worldPointForHex(from.x,from.y),b=worldPointForHex(to.x,to.y),squash=HEX_ROW/(HEX_W*Math.sqrt(3)/2);
 return Math.hypot(b.x-a.x,(b.y-a.y)/squash)/HEX_W*TACTICAL_FEET_PER_HEX;
}
function prepareRangedAim(unit,target,duration,kind='arrow'){
 if(!unit||!target)return;
 const flight=solveMissileFlight(missileDistanceFeet(unit,target),missileHeightFeet(unit),target.environmentImpact?(target.environmentImpact.height||0)/missilePixelsPerFoot():target.alive==null&&!target.heightInches?0:missileHeightFeet(target),missileSpeedFeet(unit,kind));
 unit.rangedAim=flight?{angle:flight.angle,started:performance.now(),releaseAt:performance.now()+duration}:null;
}
function missileFlightPlan(attacker,defender,start,end,endHeight,kind){
 const ppf=missilePixelsPerFoot(),startHeight=missileHeightFeet(attacker);
 // Ground-plane length is independent of camera rotation/zoom. Scattered
 // endpoints retain their own distance, including shots into empty ground.
 const from=hexCenter(attacker.x,attacker.y),to=hexCenter(defender.x,defender.y);
 const a=battlefieldProjectVector({x:start.x-from.x,y:start.y-from.y+startHeight*ppf},true);
 const b=battlefieldProjectVector({x:end.x-to.x,y:end.y-to.y+endHeight*ppf},true);
 const aw=worldPointForHex(attacker.x,attacker.y),bw=worldPointForHex(defender.x,defender.y),squash=HEX_ROW/(HEX_W*Math.sqrt(3)/2);
 const distance=Math.hypot(bw.x+b.x-aw.x-a.x,(bw.y+b.y-aw.y-a.y)/squash)/HEX_W*TACTICAL_FEET_PER_HEX;
 const flight=solveMissileFlight(distance,startHeight,endHeight,missileSpeedFeet(attacker,kind));
 // Admission ranges are normally inside ballistic reach; never invent a
 // higher launch speed for an impossible shot.
 if(!flight)return null;
 return {...flight,arcHeight:flight.gravity*flight.seconds*flight.seconds/8*ppf};
}
function missileArcAt(fx,t){return fx.ballistic?4*t*(1-t)*(fx.arcHeight||0):Math.sin(Math.PI*t)*(fx.arcHeight||0);}
function missileAngleAt(fx,t){return Math.atan2(fx.end.y-fx.start.y-(fx.ballistic?4*(1-2*t)*(fx.arcHeight||0):Math.PI*Math.cos(Math.PI*t)*(fx.arcHeight||0)),fx.end.x-fx.start.x);}

// Clip the trail to the distance actually flown, following the same arc as
// the missile. Walking backward stops at release, never behind the shooter.
function missileTrailPoints(fx,t,offset,maxLength=96){
 const end=Math.max(0,Math.min(1,t)),points=[];
 if(!end)return points;
 const point=u=>({x:fx.start.x+(fx.end.x-fx.start.x)*u,y:fx.start.y+(fx.end.y-fx.start.y)*u-missileArcAt(fx,u)});
 let previous=point(end),distance=0;
 for(let i=1;i<=24;i++){
  const next=point(end*(1-i/24)),length=Math.hypot(next.x-previous.x,next.y-previous.y);
  if(length>0){
   const from=Math.max(offset,distance),to=Math.min(offset+maxLength,distance+length);
   const interpolate=d=>({x:previous.x+(next.x-previous.x)*(d-distance)/length,y:previous.y+(next.y-previous.y)*(d-distance)/length});
   if(to>from){if(!points.length)points.push(interpolate(from));points.push(interpolate(to));}
  }
  distance+=length;if(distance>=offset+maxLength)break;previous=next;
 }
 return points;
}

/* Presentation dependencies: playBowReleaseSound/playBowImpactSound in bow-audio.js;
 * presentCombatFrame in the shared scheduler bridge. No independent frame loop.
 */
/* Combat owner: combat-effect-animation.js. Classic-script boundary; shared engine state and
 * service dependencies are documented in docs/COMBAT_ARCHITECTURE.md.
 * Extracted without changing rule or presentation bodies. */

// Presentation-only projection using the same solar direction and physical scale as walls.
function combatArrowShadowPoint(screen,elevation=0,wall=null){
  const solar=globalThis.adventurePartySolar?.state?.();
  if(!solar||solar.direction.y<=.00001)return null;
  const style=typeof explorationEncounterApi!=='undefined'?explorationEncounterApi?.SCENE_STYLE:null;
  const terrain=typeof combatSceneTerrain!=='undefined'?combatSceneTerrain:null;
  const cell=style?.cellMetres||3,wallHeight=style?.wallMetres||3.5,wallPixels=style?.tacticalWallPixels||35;
  const cellW=terrain?.cellW||HEX_W*2,cellH=terrain?.cellH||cellW*HEX_ROW/(HEX_W*Math.sqrt(3)/2);
  const origin=screenPointForWorld({x:0,y:0});
  const point=battlefieldProjectVector({x:screen.x-origin.x,y:screen.y+elevation-origin.y},true);
  if(typeof isIndoorWorldPoint==='function'&&isIndoorWorldPoint(point))return null;
  const den=Math.max(solar.direction.y,Math.hypot(solar.direction.x,solar.direction.z)/6);
  const vx=solar.direction.x*cellW/cell,vy=solar.direction.z*cellH/cell,vh=den*wallPixels/wallHeight;
  let travel=elevation/vh;
  if(wall){
    const nx=-(wall.b.y-wall.a.y),ny=wall.b.x-wall.a.x,dot=vx*nx+vy*ny;
    if(Math.abs(dot)<1e-8)return null;
    travel=((point.x-wall.a.x)*nx+(point.y-wall.a.y)*ny)/dot;
    if(travel<0||elevation-vh*travel<0)return null;
  }
  return screenPointForWorld({x:point.x-vx*travel,y:point.y-vy*travel},Math.max(0,elevation-vh*travel));
}

// Shared physical-arrow silhouette for flight and retained impacts.
function drawCombatArrowSilhouette(tail,tip,{tailHeight=16,tipHeight=16,wall=null}={}){
  const visual=globalThis.AdventurePartyArrowVisual;
  function shape(a,b,isShadow){
    const image=isShadow?visual.shadowImage:visual.image;if(!image)return;
    const dx=b.x-a.x,dy=b.y-a.y,length=Math.hypot(dx,dy)||1;
    ctx.save();ctx.translate(a.x,a.y);ctx.rotate(Math.atan2(dy,dx));if(isShadow)ctx.globalAlpha*=.38;
    ctx.drawImage(image,0,-length/8,length,length/4);ctx.restore();
  }
  ctx.save();ctx.lineCap='round';ctx.lineJoin='round';
  if(typeof combatGpu!=='undefined'&&combatGpu?.projectedShadows){if(wall)queueCombatArrowGpuShadow(tail,tip,{tailHeight,tipHeight,wall});}
  else{
    const shadowTail=combatArrowShadowPoint(tail,tailHeight,wall),shadowTip=combatArrowShadowPoint(tip,tipHeight,wall);
    if(shadowTail&&shadowTip){ctx.save();ctx.shadowColor='rgba(0,0,0,.3)';ctx.shadowBlur=1.3;shape(shadowTail,shadowTip,true);ctx.restore();}
  }
  shape(tail,tip,false);ctx.restore();
}

// Drive the handoff from the projectile's own frame clock: no second animation loop.
function createRangedFlightCamera(attacker,target,start,end){
 if(typeof rangedFramingEnabled==='undefined'||rangedFramingEnabled||!attacker||!target)return null;
 const from={x:camera.x,y:camera.y},a=hexCenter(attacker.x,attacker.y),b=hexCenter(target.x,target.y);
 if(Math.hypot(a.x-b.x,a.y-b.y)<1)return null;
 const combat=game,generation=++rangedCameraGeneration;
 if(!rangedCameraReturn||rangedCameraReturn.game!==combat)rangedCameraReturn={game:combat,actor:attacker.id??attacker,zoom:battlefieldZoom};
 return {cancelled:()=>game!==combat,at(t){
  const progress=Math.max(0,Math.min(1,(t-.18)/.55)),ease=progress*progress*progress*(progress*(progress*6-15)+10);
  if(generation===rangedCameraGeneration&&!rangedFramingEnabled){camera.x=from.x+(target.x-from.x)*ease;camera.y=from.y+(target.y-from.y)*ease;}
  const currentA=hexCenter(attacker.x,attacker.y),currentB=hexCenter(target.x,target.y);
  return {start:{x:start.x+currentA.x-a.x,y:start.y+currentA.y-a.y},end:{x:end.x+currentB.x-b.x,y:end.y+currentB.y-b.y}};
 }};
}

async function animateArrowProjectile(attacker,defender,hit){
  const from=hexCenter(attacker.x,attacker.y);
  const to=hexCenter(defender.x,defender.y);

  const startPoint=attacker.bowReleaseScreenPoint||{x:from.x,y:from.y-missileHeightFeet(attacker)*missilePixelsPerFoot()};
  delete attacker.bowReleaseScreenPoint;

  const environmentImpact=defender.environmentImpact||(!hit&&typeof resolveEnvironmentArrow==='function'?resolveEnvironmentArrow(attacker,defender):null);
  let endPoint=environmentImpact?environmentArrowScreen(environmentImpact):hit
    ? {x:to.x,y:to.y-missileHeightFeet(defender)*missilePixelsPerFoot()}
    : arrowMissEndpoint(attacker,defender);

  let planned=null;
  if(hit&&!environmentImpact&&globalThis.adventurePartyDirectUnits?.prepareArrowImpact){
    const a=worldPointForHex(attacker.x,attacker.y),b=worldPointForHex(defender.x,defender.y);
    planned=globalThis.adventurePartyDirectUnits.prepareArrowImpact(defender,{point:endPoint,worldDirection:{x:b.x-a.x,y:b.y-a.y},angle:0});
    if(planned)endPoint=planned.point;
  }

  const distance=Math.hypot(
    endPoint.x-startPoint.x,
    endPoint.y-startPoint.y
  );

  const cameraFlight=typeof createRangedFlightCamera==='function'?createRangedFlightCamera(attacker,defender,startPoint,endPoint):null;
  const endHeight=environmentImpact?(environmentImpact.height||0)/missilePixelsPerFoot():missileHeightFeet(defender);
  const flight=missileFlightPlan(attacker,defender,startPoint,endPoint,endHeight,'arrow');
  if(!flight)return {cancelled:true};
  const duration=flight.seconds*1000;
  if(environmentImpact)environmentImpact.flightAngle=Math.atan2(flight.speed*Math.sin(flight.angle)-flight.gravity*flight.seconds,flight.speed*Math.cos(flight.angle));

  const bowFlight=playBowReleaseSound(attacker);
  const started=performance.now();

  let ownedFx=null;
  while(true){
    if(cameraFlight?.cancelled()){bowFlight?.stop();projectileFx=null;return {cancelled:true};}
    const elapsed=performance.now()-started;
    const t=Math.min(1,elapsed/duration);

    projectileFx=ownedFx={
      kind:"arrow",
      ...(cameraFlight?cameraFlight.at(t):{start:startPoint,end:endPoint}),
      t,
      arcHeight:flight.arcHeight,ballistic:true,startHeight:flight.startHeight*missilePixelsPerFoot(),endHeight:flight.endHeight*missilePixelsPerFoot()
    };

    await presentCombatFrame();
    if(projectileFx!==ownedFx){bowFlight?.stop();return {cancelled:true};}

    if(t>=1) break;

  }

  projectileFx=null;
  // Any failed shot, including walls, ground, glass and stray arrows, uses Mud Thud.
  // Successful target contact is confirmed by the resolver after Mirror Image.
  if(!hit)playBowImpactSound(attacker,false);
  if(environmentImpact)await finishEnvironmentArrow(attacker,environmentImpact);
  await presentCombatFrame();
  if(hit&&!environmentImpact){
    const a=worldPointForHex(attacker.x,attacker.y),b=worldPointForHex(defender.x,defender.y);
    return {impact:{planned,point:{...ownedFx.end},worldDirection:{x:b.x-a.x,y:b.y-a.y},angle:Math.atan2(flight.speed*Math.sin(flight.angle)-flight.gravity*flight.seconds,flight.speed*Math.cos(flight.angle))}};
  }
}

async function animateSlingProjectile(attacker,defender,hit){
  const ground=hexCenter(attacker.x,attacker.y);
  const startPoint={x:ground.x,y:ground.y-missileHeightFeet(attacker)*missilePixelsPerFoot()};
  const endPoint=hit
    ? {x:hexCenter(defender.x,defender.y).x,y:hexCenter(defender.x,defender.y).y-missileHeightFeet(defender)*missilePixelsPerFoot()}
    : slingMissEndpoint(attacker,defender);

  const distance=Math.hypot(endPoint.x-startPoint.x,endPoint.y-startPoint.y);
  const cameraFlight=typeof createRangedFlightCamera==='function'?createRangedFlightCamera(attacker,defender,startPoint,endPoint):null;
  const flight=missileFlightPlan(attacker,defender,startPoint,endPoint,hit?missileHeightFeet(defender):0,'rock');
  if(!flight)return {cancelled:true};
  const duration=flight.seconds*1000,arcHeight=flight.arcHeight;
  const started=performance.now();

  let ownedFx=null;
  while(true){
    if(cameraFlight?.cancelled()){projectileFx=null;return {cancelled:true};}
    const elapsed=performance.now()-started;
    const t=Math.min(1,elapsed/duration);

    projectileFx=ownedFx={
      kind:"rock",
      ...(cameraFlight?cameraFlight.at(t):{start:startPoint,end:endPoint}),
      t,
      arcHeight,ballistic:true
    };

    await presentCombatFrame();
    if(projectileFx!==ownedFx)return;

    if(t>=1) break;


  }

  projectileFx=null;
  await presentCombatFrame();
}

async function animateMagicMissile(attacker,defender,index,total){
  const from=hexCenter(attacker.x,attacker.y);
  const to=hexCenter(defender.x,defender.y);
  const sideOffset=(index-(total-1)/2)*5;

  const start={x:from.x+sideOffset,y:from.y-20};
  const end={x:to.x+sideOffset*0.5,y:to.y-15};
  const duration=combatEffectDuration(190);
  const started=performance.now();

  let ownedFx=null;
  while(true){
    const elapsed=performance.now()-started;
    const t=Math.min(1,elapsed/duration);

    projectileFx=ownedFx={lightPath:{from:{x:attacker.x,y:attacker.y},to:{x:defender.x,y:defender.y}},kind:"magic-missile",start,end,t,arcHeight:0};
    await presentCombatFrame();
    if(projectileFx!==ownedFx)return;

    if(t>=1) break;

  }

  projectileFx=null;
  await presentCombatFrame();
}

async function animateElementalArrowProjectile(
  attacker,
  defender,
  kind="flame-arrow",
  index=0,
  total=1
){
  if(!attacker || !defender) return;

  const from=hexCenter(attacker.x,attacker.y);
  const to=hexCenter(defender.x,defender.y);

  const sideOffset=
    (
      index-
      (Math.max(1,total)-1)/2
    )*
    4;

  const start={
    x:from.x+sideOffset,
    y:from.y-20
  };

  const end={
    x:to.x+sideOffset*0.35,
    y:to.y-15
  };

  const distance=
    Math.hypot(
      end.x-start.x,
      end.y-start.y
    );

  const duration=combatEffectDuration(Math.max(
      170,
      Math.min(
        300,
        125+
        distance*0.24
      )
    ));

  const started=performance.now();

  let ownedFx=null;
  while(true){
    const elapsed=
      performance.now()-started;

    const t=
      Math.min(
        1,
        elapsed/duration
      );

    projectileFx=ownedFx={lightPath:{from:{x:attacker.x,y:attacker.y},to:{x:defender.x,y:defender.y}},
      kind,
      start,
      end,
      t,
      arcHeight:0
    };

    await presentCombatFrame();
    if(projectileFx!==ownedFx)return;

    if(t>=1) break;

  }

  projectileFx=null;
  // Only fiery arrows transfer heat; acid arrows share this animation.
  if(kind==="flame-arrow" && typeof combatGpu!=="undefined")combatGpu?.meltSnow?.([defender],1);
  await presentCombatFrame();
}

async function animateFireballProjectile(caster,targetHex){
  const startCenter=hexCenter(caster.x,caster.y);
  const endCenter=hexCenter(targetHex.x,targetHex.y);

  const start={
    x:startCenter.x,
    y:startCenter.y-18
  };

  const end=targetHex.windowImpact
    ? screenPointForWorld(targetHex.windowImpact,15)
    : {x:endCenter.x,y:endCenter.y-7};

  const duration=combatEffectDuration(280);
  const started=performance.now();

  let ownedFx=null;
  while(true){
    const elapsed=performance.now()-started;
    const t=Math.min(1,elapsed/duration);

    projectileFx=ownedFx={lightPath:{from:{x:caster.x,y:caster.y},to:{x:targetHex.x,y:targetHex.y}},
      kind:"fireball",
      start,
      end,
      t,
      arcHeight:0
    };

    await presentCombatFrame();
    if(projectileFx!==ownedFx)return;

    if(t>=1) break;

  }

  projectileFx=null;
  await presentCombatFrame();
}

async function animateFireballExplosion(targetHex,radiusHexes,blastCells=null){
  const duration=combatEffectDuration(820);
  const started=performance.now();
  const radius=Math.max(1,Number(radiusHexes)||1);
  const cells=(blastCells?.length ? blastCells : fireballBlastCells(targetHex))
    .map(cell=>({...cell}));

  if(globalThis.adventurePartyTreeMotion){const treeBlast=worldPointForHex(targetHex.x,targetHex.y);globalThis.adventurePartyTreeMotion?.blast({x:treeBlast.x,z:treeBlast.y/.568329,radius:(radius+3)*HEX_W,strength:1.4,started:started/1000});if(typeof ensureGroundCoverAnimation==='function')ensureGroundCoverAnimation();}
  warmCombatGround(cells);
  addTerrainScorch(cells);
  if(typeof combatGpu!=="undefined")combatGpu?.featherSnow?.(cells,HEX_W*.85,HEX_ROW/(HEX_W*Math.sqrt(3)/2));
  igniteFirTrees(cells);
  const ownedFx=fireballExplosionFx={
    x:targetHex.x,
    y:targetHex.y,
    radiusHexes:radius,
    cells,
    maxVolumeDistance:Math.max(
      radius,
      ...cells.map(cell=>
        Number.isFinite(cell.volumeDistance)
          ? cell.volumeDistance
          : hexDistance(targetHex,cell)
      )
    ),
    started,
    duration
  };

  while(true){
    const elapsed=performance.now()-started;
    await presentCombatFrame();
    if(fireballExplosionFx!==ownedFx)return;
    if(elapsed>=duration) break;

  }

  fireballExplosionFx=null;
  await presentCombatFrame();
}

async function animateColorSprayEffect(caster,targetHex,cells){
  const duration=combatEffectDuration(1500);
  const started=performance.now();

  const ownedFx=colorSprayFx={
    casterId:caster.id,
    targetHex:{x:targetHex.x,y:targetHex.y},
    cells:(cells || []).map(cell=>({x:cell.x,y:cell.y})),
    started,
    duration
  };

  playColorSpraySound();

  while(true){
    const elapsed=performance.now()-started;
    await presentCombatFrame();
    if(colorSprayFx!==ownedFx)return;
    if(elapsed>=duration) break;

  }

  colorSprayFx=null;
  await presentCombatFrame();
}

async function animateMagicEffectOnUnits(units,kind="generic",options={}){
  const targets=(units || []).filter(unit=>unit?.alive && !unit.fled);
  if(!targets.length) return;

  const staggerMs=combatEffectDuration(Math.min(55,Math.max(24,260/Math.max(1,targets.length))));
  const effectDuration=combatEffectDuration(680);
  const started=performance.now();

  const ownedFx=magicEffectFx=targets.map((unit,index)=>({
    unitId:unit.id,
    kind,
    started:started+index*staggerMs,
    duration:effectDuration,
    soundPlayed:false
  }));

  const totalDuration=effectDuration+(targets.length-1)*staggerMs;

  while(true){
    const now=performance.now();

    magicEffectFx.forEach((fx,index)=>{
      if(!fx.soundPlayed && now>=fx.started){
        fx.soundPlayed=true;
        if(options.playSound!==false){
          playMagicEffectSound(fx.kind,index);
        }
      }
    });

    await presentCombatFrame();
    if(magicEffectFx!==ownedFx)return;
    if(now-started>=totalDuration) break;

  }

  magicEffectFx=[];
  await presentCombatFrame();
}

async function animateSpellSurfaceFlash(cells,color=[255,128,35]){
 const duration=combatEffectDuration(450),started=performance.now();const ownedFx=spellSurfaceFlashFx={cells,started,duration,color};
 try{while(performance.now()-started<duration){await presentCombatFrame();if(spellSurfaceFlashFx!==ownedFx)return;}}
 finally{if(spellSurfaceFlashFx===ownedFx){spellSurfaceFlashFx=null;await presentCombatFrame();}}
}

async function animateDragonBreath(dragon,plan){
  const duration=combatEffectDuration(1050);
  const started=performance.now();
  const source=dragonBreathSourceHex(dragon,plan.target);

  const ownedFx=dragonBreathFx={
    dragonId:dragon.id,
    source,
    directionIndex:source.directionIndex,
    cells:plan.cells.map(cell=>({...cell})),
    rangeHexes:Math.max(1,Number(dragon.breathWeapon?.rangeHexes)||9),
    started,
    duration
  };

  playDragonBreathSound();

  while(true){
    const elapsed=performance.now()-started;
    await presentCombatFrame();
    if(dragonBreathFx!==ownedFx)return;
    if(elapsed>=duration) break;

  }

  dragonBreathFx=null;
  await presentCombatFrame();
}

function drawArrowBloodBurst(burst){
  if(!isHexVisibleToFriendlyParty(burst.hex.x,burst.hex.y))return;
  const age=(performance.now()-burst.started)/1000;ctx.save();
  ctx.fillStyle='#74181b';ctx.globalAlpha=.9;
  ctx.filter='brightness('+Math.max(.08,Math.min(1,combatSpriteBrightness({...burst.hex,alive:true})))+')';
  for(const drop of burst.drops){const flightAge=age-(drop.delay||0);if(drop.settled||flightAge<0||flightAge>=drop.duration)continue;
    const t=flightAge/drop.duration,world={x:burst.origin.x+(drop.end.x-burst.origin.x)*t,y:burst.origin.y+(drop.end.y-burst.origin.y)*t};
    const height=Math.max(0,drop.height+drop.up*flightAge-drop.gravity*flightAge*flightAge/2),p=screenPointForWorld(world,height);
    ctx.beginPath();ctx.ellipse(p.x,p.y,drop.size,drop.size*1.45,0,0,Math.PI*2);ctx.fill();
  }ctx.restore();
}

// Continuous presentation flames. Stable particle phases prevent frame-to-frame popping.
function drawFlowingFlame(x,y,width,height,time,seed=0,alpha=1){
  const phase=time*.001, sway=Math.sin(phase*7+seed)*width*.22;
  ctx.save();ctx.globalAlpha*=alpha;ctx.globalCompositeOperation='lighter';
  const glow=ctx.createRadialGradient(x,y-height*.3,0,x,y-height*.3,height*.8);
  glow.addColorStop(0,'rgba(255,99,8,.17)');glow.addColorStop(1,'rgba(255,50,0,0)');ctx.fillStyle=glow;ctx.fillRect(x-height,y-height*1.3,height*2,height*2);
  for(let i=0;i<3;i++){
    const scale=1-i*.24,h=height*scale*(.88+.12*Math.sin(phase*11+seed)),w=width*scale;
    const gradient=ctx.createLinearGradient(x,y,x,y-h);gradient.addColorStop(0,i===2?'#fff1a3':'#ffb520');gradient.addColorStop(.45,i===2?'#ffb62b':'#f65b08');gradient.addColorStop(1,'rgba(215,35,0,0)');ctx.fillStyle=gradient;
    ctx.beginPath();ctx.moveTo(x-w*.5,y);ctx.bezierCurveTo(x-w,y-h*.4,x+sway-w*.2,y-h*.75,x+sway,y-h);ctx.bezierCurveTo(x+sway+w*.5,y-h*.65,x+w*.7,y-h*.2,x+w*.5,y);ctx.fill();
  }ctx.restore();
}
// One decoded asset, independent positioned voices; only active fires allocate nodes.
const burningTreeAudio={buffer:null,pending:null,failed:false,voices:new Map(),timer:null,next:0};
function syncBurningTreeAudio(){
  const state=burningTreeAudio,now=performance.now();if(now<state.next)return;state.next=now+200;
  const active=currentScreen==='combat'&&audioEnabled&&audioReady&&audioCtx?.state==='running';
  const fires=active?Object.values(game?.firFireStates||{}).filter(f=>f.state==='burning'):[],keys=new Set(fires.map(f=>f.x+','+f.y));
  for(const [key,voice] of state.voices)if(!keys.has(key)){voice.source.stop();voice.source.disconnect();voice.gain.disconnect();voice.pan.disconnect();state.voices.delete(key);}
  if(!fires.length){if(state.timer){clearInterval(state.timer);state.timer=null;}return;}
  if(!state.timer)state.timer=setInterval(syncBurningTreeAudio,250);
  if(!state.buffer){if(!state.pending&&!state.failed)state.pending=fetch('assets/audio/fire-crackling-loop.mp3').then(r=>{if(!r.ok)throw new Error('Fire audio '+r.status);return r.arrayBuffer();}).then(data=>audioCtx.decodeAudioData(data)).then(buffer=>{state.buffer=buffer;state.next=0;syncBurningTreeAudio();}).catch(error=>{state.failed=true;console.warn('Burning-tree audio unavailable',error);}).finally(()=>state.pending=null);return;}
  const listener=(game.session?.controlledActorId&&getUnitById(game.session.controlledActorId))||game.player||getUnitById(game.active),center=listener?hexCenter(listener.x,listener.y):{x:BATTLEFIELD_LOGICAL_WIDTH/2,y:BATTLEFIELD_LOGICAL_HEIGHT/2};
  for(const fire of fires){const key=fire.x+','+fire.y;let voice=state.voices.get(key);if(!voice){const source=audioCtx.createBufferSource(),gain=audioCtx.createGain(),pan=audioCtx.createStereoPanner();source.buffer=state.buffer;source.loop=true;source.connect(gain);gain.connect(pan);pan.connect(sfxGain);gain.gain.value=0;source.start(0,Math.random()*state.buffer.duration);voice={source,gain,pan};state.voices.set(key,voice);}
    const pos=hexCenter(fire.x,fire.y),distance=Math.hypot(pos.x-center.x,pos.y-center.y)/HEX_W;
    voice.gain.gain.setTargetAtTime(.24/(1+distance*distance*.18)/Math.sqrt(Math.max(1,fires.length*.35)),audioCtx.currentTime,.12);
    voice.pan.pan.setTargetAtTime(Math.max(-1,Math.min(1,(pos.x-center.x)/(HEX_W*7))),audioCtx.currentTime,.12);
  }
}
