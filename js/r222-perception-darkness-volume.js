/*
  R222 — AUTHORITATIVE PERCEPTION + RADIAL DARKNESS VOLUME
  ========================================================
  Combat rule:
    Position is not perception.

  A unit's physical adjacency, real coordinates, or presence in the unit list
  never grants an automated combatant permission to attack it. Current visual
  perception is resolved through one query that combines invisibility,
  blindness, architecture, fog/cloud/darkness, and multi-hex footprints.

  Presentation rule:
    Darkness remains hex-based for gameplay, but its visible presentation is a
    soft radial volume instead of black-filled tactical tiles.
*/


/* ============================================================
   AUTHORITATIVE UNIT PERCEPTION
   ============================================================ */

function r222ObserverCanUseVision(observer){
  return !!(
    observer?.alive &&
    !observer.fled &&
    !getUnitEffect(observer,"blind") &&
    !getUnitEffect(observer,"sleep") &&
    !getUnitEffect(observer,"unconscious")
  );
}

function r222UnitCurrentlyVisible(observer,target){
  if(!observer || !target) return false;
  if(observer.id===target.id) return true;

  if(
    !r222ObserverCanUseVision(observer) ||
    !target.alive ||
    target.fled
  ){
    return false;
  }

  /*
    Keep the established invisibility / Glitterdust / Detect Invisibility
    subsystem as the special-vision gate. That function intentionally does not
    answer ordinary fog/wall LOS, which is resolved below.
  */
  if(!unitVisibleToObserver(observer,target)){
    return false;
  }

  const sourceCells=
    occupiedHexesAt(
      observer,
      observer.x,
      observer.y
    );

  const targetCells=
    occupiedHexesAt(
      target,
      target.x,
      target.y
    );

  /*
    Multi-hex entities are visible if ANY occupied observer cell can see ANY
    occupied target cell. A one-hex creature standing inside dense fog or
    Darkness cannot see an adjacent outside cell because the shared obscuring
    volume query blocks sight from its source cell.
  */
  for(const sourceCell of sourceCells){
    for(const targetCell of targetCells){
      if(
        !lineOfSightBlockedBetweenHexes(
          sourceCell,
          targetCell
        )
      ){
        return true;
      }
    }
  }

  return false;
}

function r222PerceptionState(observer,target){
  if(!observer || !target){
    return {
      state:"unknown",
      exact:false,
      x:null,
      y:null,
      confidence:0
    };
  }

  if(r222UnitCurrentlyVisible(observer,target)){
    return {
      state:"visible",
      exact:true,
      x:target.x,
      y:target.y,
      confidence:1
    };
  }

  /*
    MOB memory is deliberately consulted only after current sight fails.
    Intelligence determines how long the remembered position remains useful,
    but never reveals the target's current hidden coordinates.
  */
  if(
    observer.controller==="mob" &&
    typeof r220TargetMemoryRecord==="function"
  ){
    const record=
      r220TargetMemoryRecord(
        observer,
        target
      );

    if(record){
      return {
        state:"remembered",
        exact:false,
        x:record.x,
        y:record.y,
        confidence:
          Math.max(
            0,
            Math.min(
              1,
              Number(record.confidence)||0
            )
          )
      };
    }
  }

  return {
    state:"unknown",
    exact:false,
    x:null,
    y:null,
    confidence:0
  };
}

function r222IsAutomatedAttacker(unit){
  if(!unit) return false;

  if(
    unit.controller==="mob" ||
    unit.controller==="npc"
  ){
    return true;
  }

  return !!(
    typeof isQuickCommandUnit==="function" &&
    isQuickCommandUnit(unit)
  );
}


/*
  R220's hazard/memory system asks this function at runtime. Repoint it to the
  authoritative perception query so Intelligence uses honest information.
*/
if(typeof r220MobCanSeeUnit==="function"){
  r220MobCanSeeUnit=
    r222UnitCurrentlyVisible;
}


/*
  Hostile enumeration now means "hostiles this observer can currently see".
  R220 remembered-target pursuit uses its own memory list and therefore remains
  available to MOBs after current LOS is lost.
*/
AdventurePartyCombatServices.register('hostileCombatantsFor','r222-perception-darkness-volume.js:184:hostileCombatantsFor',function(unit){
  if(!unit) return [];

  return activeCombatants().filter(other=>
    other.id!==unit.id &&
    other.faction!==unit.faction &&
    r222UnitCurrentlyVisible(unit,other)
  );
});


AdventurePartyCombatServices.register('nearestLivingPartyTarget','r222-perception-darkness-volume.js:195:nearestLivingPartyTarget',function(fromUnit){
  return livingPartyMembers()
    .filter(target=>
      r222UnitCurrentlyVisible(
        fromUnit,
        target
      )
    )
    .slice()
    .sort((a,b)=>
      unitDistance(fromUnit,a)-
        unitDistance(fromUnit,b) ||
      a.id.localeCompare(b.id)
    )[0] || null;
});


/* ============================================================
   ATTACK / REACTION PERCEPTION GATES
   ============================================================ */

const r222BaseCanMeleeAttackTarget=AdventurePartyCombatServices.current('canMeleeAttackTarget');

AdventurePartyCombatServices.register('canMeleeAttackTarget','r222-perception-darkness-volume.js:219:canMeleeAttackTarget',function(attacker,target){
  if(
    !r222BaseCanMeleeAttackTarget(
      attacker,
      target
    )
  ){
    return false;
  }

  if(
    target &&
    attacker?.faction!==target.faction &&
    r222IsAutomatedAttacker(attacker)
  ){
    return r222UnitCurrentlyVisible(
      attacker,
      target
    );
  }

  return true;
});


const r222BaseMobCanMissileAttack=AdventurePartyCombatServices.current('mobCanMissileAttack');

AdventurePartyCombatServices.register('mobCanMissileAttack','r222-perception-darkness-volume.js:247:mobCanMissileAttack',function(mob,target){
  if(
    !r222UnitCurrentlyVisible(
      mob,
      target
    )
  ){
    return false;
  }

  return r222BaseMobCanMissileAttack(
    mob,
    target
  );
});


const r222BaseUnitCanMakeLeavingHexFreeAttack=AdventurePartyCombatServices.current('unitCanMakeLeavingHexFreeAttack');

AdventurePartyCombatServices.register('unitCanMakeLeavingHexFreeAttack','r222-perception-darkness-volume.js:267:unitCanMakeLeavingHexFreeAttack',function(
  attacker,
  mover
){
  if(
    !r222BaseUnitCanMakeLeavingHexFreeAttack(
      attacker,
      mover
    )
  ){
    return false;
  }

  /*
    Physical adjacency does not itself reveal that somebody left the hex.
    This closes the free-attack leak for creatures blinded by fog/darkness.
  */
  return r222UnitCurrentlyVisible(
    attacker,
    mover
  );
});


AdventurePartyCombatServices.register('maybeTriggerPlayerGuard','r222-perception-darkness-volume.js:291:maybeTriggerPlayerGuard',function(mob){
  const guarder=
    livingPartyMembers()
      .filter(unit=>
        isPlayerControlledUnit(unit) &&
        unit.guard &&
        mob?.alive &&
        !mob.fled &&
        mob.faction!==unit.faction &&
        canMeleeReach(unit,mob) &&
        r222UnitCurrentlyVisible(unit,mob) &&
        !wasAdjacentWhenGuardSet(unit,mob)
      )
      .sort(
        (a,b)=>
          a.id.localeCompare(b.id)
      )[0];

  if(!guarder) return false;

  guarder.guard=false;
  guarder.guardBaselineAdjacentIds=[];

  log(
    `GUARD! ${guarder.name} attacks ${mob.name} as it newly enters an adjacent visible hex.`,
    "good"
  );

  setUnitActionBanner(
    guarder,
    `Guard Attack with ${unitActionWeapon(guarder)}`
  );

  attack(guarder,mob);
  updateUi();
  draw();

  return true;
});


/*
  Last line of defense: even if a future AI/reaction routine accidentally hands
  an automated combatant a hidden live target object, the central attack
  resolver refuses to exploit those hidden coordinates.
*/



/* ============================================================
   PERCEPTION-AWARE MOB PATH PLANNING
   ============================================================ */

function r222PlanningCellBlocked(mob,cell){
  if(
    !mob ||
    !cell ||
    !inside(cell.x,cell.y) ||
    isWall(cell.x,cell.y) ||
    (typeof isFirBlockedHex==="function" && isFirBlockedHex(cell.x,cell.y))
  ){
    return true;
  }

  for(const other of allUnits()){
    if(
      !other ||
      other.id===mob.id ||
      !other.alive ||
      other.fled ||
      !unitOccupiesHex(
        other,
        cell.x,
        cell.y
      )
    ){
      continue;
    }

    /*
      MOBs always know where their allies are. A hostile creature blocks route
      planning only if the MOB can currently perceive it. Hidden hostiles are
      therefore not silently used as invisible pathfinding obstacles.
    */
    if(other.faction===mob.faction){
      return true;
    }

    if(
      r222UnitCurrentlyVisible(
        mob,
        other
      )
    ){
      return true;
    }
  }

  return false;
}

function r222PlanningCanStandAt(
  mob,
  x,
  y,
  facingHex=facingDirectionIndex(mob)
){
  if(!mob) return false;

  for(
    const cell of occupiedHexesAt(
      mob,
      x,
      y,
      facingHex
    )
  ){
    if(
      r222PlanningCellBlocked(
        mob,
        cell
      )
    ){
      return false;
    }
  }

  return true;
}

function r222PlanningTransitionBlocked(
  mob,
  from,
  to,
  facingHex=facingDirectionIndex(mob)
){
  if(!mob || !from || !to){
    return true;
  }

  if(
    !r222PlanningCanStandAt(
      mob,
      to.x,
      to.y,
      facingHex
    )
  ){
    return true;
  }

  if(typeof combatWaterStepCost==='function'&&!Number.isFinite(combatWaterStepCost(mob,from,to,facingHex)))return true;
  const sourceCells=
    occupiedHexesAt(
      mob,
      from.x,
      from.y,
      facingHex
    );

  const targetCells=
    occupiedHexesAt(
      mob,
      to.x,
      to.y,
      facingHex
    );

  for(
    let i=0;
    i<Math.min(
      sourceCells.length,
      targetCells.length
    );
    i++
  ){
    if(
      architecturalWallBlocksStep(
        sourceCells[i],
        targetCells[i]
      )
    ){
      return true;
    }
  }

  return false;
}


/*
  R220's weighted search remains authoritative for Intelligence/hazard cost,
  but its occupancy gate is replaced with perception-aware planning. This means
  an unseen adjacent enemy no longer causes a MOB to magically route around the
  occupied hex. If the MOB actually tries to enter that hidden occupied hex,
  the normal movement execution still stops at the physical collision.
*/
AdventurePartyCombatServices.register('r220WeightedPathSearch','r222-perception-darkness-volume.js:486:r220WeightedPathSearch',function(
  mob,
  start,
  {
    goalTest,
    maxSteps=Infinity,
    heuristic=null
  }={}
){
  if(
    !mob ||
    typeof goalTest!=="function"
  ){
    return null;
  }

  const startKey=
    key(start.x,start.y);

  const frontier=[{
    x:start.x,
    y:start.y,
    steps:0,
    cost:0,
    priority:0
  }];

  const bestCost=
    new Map([[startKey,0]]);

  const bestSteps=
    new Map([[startKey,0]]);

  const came=new Map();
  let guard=0;

  while(
    frontier.length &&
    guard<6000
  ){
    guard++;

    frontier.sort((a,b)=>
      a.priority-b.priority ||
      a.cost-b.cost ||
      a.steps-b.steps
    );

    const cur=
      frontier.shift();

    const curKey=
      key(cur.x,cur.y);

    if(
      cur.cost>
      (
        bestCost.get(curKey) ??
        Infinity
      )+
      1e-9
    ){
      continue;
    }

    if(goalTest(cur)){
      return {
        path:r220ReconstructPath(
          came,
          start,
          cur
        ),
        node:cur,
        cost:cur.cost
      };
    }

    if(cur.steps>=maxSteps){
      continue;
    }

    for(const dir of HEX_DIRS){
      const next={
        x:cur.x+dir.x,
        y:cur.y+dir.y
      };

      if(!inside(next.x,next.y)){
        continue;
      }

      if(
        r222PlanningTransitionBlocked(
          mob,
          cur,
          next
        )
      ){
        continue;
      }

      const nextSteps=
        cur.steps+(typeof combatWaterStepCost==='function'?combatWaterStepCost(mob,cur,next):1);

      if(nextSteps>maxSteps)continue;
      const nextCost=
        cur.cost+
        r220MobStepCost(mob,next,cur);

      const nk=
        key(next.x,next.y);

      const knownCost=
        bestCost.get(nk);

      const knownSteps=
        bestSteps.get(nk);

      if(
        knownCost!==undefined &&
        (
          nextCost>knownCost+1e-9 ||
          (
            Math.abs(
              nextCost-knownCost
            )<=1e-9 &&
            knownSteps!==undefined &&
            nextSteps>=knownSteps
          )
        )
      ){
        continue;
      }

      bestCost.set(
        nk,
        nextCost
      );

      bestSteps.set(
        nk,
        nextSteps
      );

      came.set(
        nk,
        {x:cur.x,y:cur.y}
      );

      const h=
        typeof heuristic==="function"
          ? Math.max(
              0,
              Number(
                heuristic(next)
              )||0
            )
          : 0;

      frontier.push({
        x:next.x,
        y:next.y,
        steps:nextSteps,
        cost:nextCost,
        priority:
          nextCost+
          h*0.01
      });
    }
  }

  return null;
});


AdventurePartyCombatServices.register('r220WeightedClosestReachable','r222-perception-darkness-volume.js:663:r220WeightedClosestReachable',function(
  mob,
  target,
  maxSteps
){
  const point=
    r220PursuitPointForTarget(
      mob,
      target
    );

  if(!point){
    return [{
      x:mob.x,
      y:mob.y
    }];
  }

  // Commit to a complete risk-weighted route before spending this turn's
  // movement. A valid detour may initially increase distance to the target.
  const route=r220WeightedPathToAdjacent(mob,target,point);
  if(route?.length>1){
    const budget=Math.max(0,maxSteps??mob.move??0),prefix=[route[0]];let spent=0;
    for(let i=1;i<route.length;i++){
      const cost=typeof combatWaterStepCost==='function'?combatWaterStepCost(mob,route[i-1],route[i]):1;
      if(!Number.isFinite(cost)||spent+cost>budget)break;
      spent+=cost;prefix.push(route[i]);
    }
    return prefix;
  }

  const start={
    x:mob.x,
    y:mob.y
  };

  const frontier=[{
    x:start.x,
    y:start.y,
    steps:0,
    cost:0
  }];

  const came=new Map();

  const bestCost=
    new Map([
      [key(start.x,start.y),0]
    ]);

  const bestSteps=
    new Map([
      [key(start.x,start.y),0]
    ]);

  let best=frontier[0];
  let bestScore=Infinity;
  let guard=0;

  const distanceFor=(node)=>{
    if(point.visible){
      return approachDistanceAt(
        mob,
        node.x,
        node.y,
        target
      );
    }

    return Math.max(
      0,
      hexDistance(
        node,
        point
      )-1
    );
  };

  const scoreFor=(node)=>
    distanceFor(node)*12+
    node.cost;

  bestScore=
    scoreFor(best);

  while(
    frontier.length &&
    guard<5000
  ){
    guard++;

    frontier.sort((a,b)=>
      a.cost-b.cost ||
      a.steps-b.steps
    );

    const cur=
      frontier.shift();

    const ck=
      key(cur.x,cur.y);

    if(
      cur.cost>
      (
        bestCost.get(ck) ??
        Infinity
      )+
      1e-9
    ){
      continue;
    }

    const score=
      scoreFor(cur);

    if(
      score<bestScore-1e-9 ||
      (
        Math.abs(
          score-bestScore
        )<=1e-9 &&
        cur.steps<best.steps
      )
    ){
      best=cur;
      bestScore=score;
    }

    if(cur.steps>=maxSteps){
      continue;
    }

    for(const dir of HEX_DIRS){
      const next={
        x:cur.x+dir.x,
        y:cur.y+dir.y
      };

      if(!inside(next.x,next.y)){
        continue;
      }

      if(
        r222PlanningTransitionBlocked(
          mob,
          cur,
          next
        )
      ){
        continue;
      }

      const nextSteps=
        cur.steps+(typeof combatWaterStepCost==='function'?combatWaterStepCost(mob,cur,next):1);

      if(nextSteps>maxSteps)continue;
      const nextCost=
        cur.cost+
        r220MobStepCost(mob,next,cur);

      const nk=
        key(next.x,next.y);

      const known=
        bestCost.get(nk);

      const knownSteps=
        bestSteps.get(nk);

      if(
        known!==undefined &&
        (
          nextCost>known+1e-9 ||
          (
            Math.abs(
              nextCost-known
            )<=1e-9 &&
            knownSteps!==undefined &&
            nextSteps>=knownSteps
          )
        )
      ){
        continue;
      }

      bestCost.set(
        nk,
        nextCost
      );

      bestSteps.set(
        nk,
        nextSteps
      );

      came.set(
        nk,
        {x:cur.x,y:cur.y}
      );

      frontier.push({
        x:next.x,
        y:next.y,
        steps:nextSteps,
        cost:nextCost
      });
    }
  }

  return r220ReconstructPath(
    came,
    start,
    best
  );
});


/* ============================================================
   DARKNESS PRESENTATION HELPERS
   ============================================================ */

function r222DarknessCenter(effect){
  if(!effect) return null;

  if(
    Number.isFinite(effect.presentationCenter?.x) &&
    Number.isFinite(effect.presentationCenter?.y)
  ){
    return {
      x:effect.presentationCenter.x,
      y:effect.presentationCenter.y
    };
  }

  const cells=
    (effect.cells || [])
      .filter(cell=>
        Number.isFinite(cell?.x) &&
        Number.isFinite(cell?.y)
      );

  if(!cells.length) return null;

  /*
    For the current 7-cell 15-foot tactical footprint, the true center is the
    cell with the minimum summed distance to all other cells. This remains
    robust if the footprint representation changes later.
  */
  const center=
    cells.slice().sort((a,b)=>{
      const scoreA=
        cells.reduce(
          (sum,cell)=>
            sum+hexDistance(a,cell),
          0
        );

      const scoreB=
        cells.reduce(
          (sum,cell)=>
            sum+hexDistance(b,cell),
          0
        );

      return (
        scoreA-scoreB ||
        a.x-b.x ||
        a.y-b.y
      );
    })[0];

  effect.presentationCenter={
    x:center.x,
    y:center.y
  };

  return {
    x:center.x,
    y:center.y
  };
}

function r222DarknessActiveCells(effect){
  return (effect?.cells || [])
    .filter(cell=>
      inside(cell.x,cell.y) &&
      hasEffectiveDarknessAtHex(
        cell.x,
        cell.y
      )
    );
}

function r222ArchitecturalCenterVisible(
  observer,
  x,
  y
){
  if(game?.condition!=="wall"){
    return true;
  }

  const context=
    observerVisibilityContext(observer);

  if(!context) return false;

  return isHexCenterInsideObserverLosCone(
    observer,
    x,
    y,
    context
  );
}

function r222ObserverCanSeeDarknessBoundaryCell(
  observer,
  cell
){
  if(
    !observer ||
    !cell ||
    !inside(cell.x,cell.y)
  ){
    return false;
  }

  if(
    observer.x===cell.x &&
    observer.y===cell.y
  ){
    return true;
  }

  if(
    !r222ArchitecturalCenterVisible(
      observer,
      cell.x,
      cell.y
    )
  ){
    return false;
  }

  /*
    An observer standing in any obscuring volume cannot visually inspect a
    remote Darkness boundary.
  */
  if(
    hasObscuringMagicAtHex(
      observer.x,
      observer.y
    )
  ){
    return false;
  }

  const cells=
    hexLineCells(
      observer,
      cell
    );

  /*
    The destination Darkness cell is allowed because this is a presentation
    query: the party can see the boundary of an opaque Darkness volume. Any
    OTHER obscuring cell on the route still blocks that view.
  */
  return !cells.some(
    (step,index)=>
      index>0 &&
      index<cells.length-1 &&
      hasObscuringMagicAtHex(
        step.x,
        step.y
      )
  );
}

function r222DarknessEffectPresentationVisible(
  effect
){
  const activeCells=
    r222DarknessActiveCells(effect);

  if(!activeCells.length) return false;

  const observers=
    friendlyVisibilityObservers();

  if(!observers.length) return true;

  return observers.some(observer=>
    activeCells.some(cell=>
      r222ObserverCanSeeDarknessBoundaryCell(
        observer,
        cell
      )
    )
  );
}

function r222DarknessCellPresentationVisible(
  x,
  y
){
  if(
    !game ||
    !inside(x,y) ||
    !hasEffectiveDarknessAtHex(x,y)
  ){
    return false;
  }

  /*
    Once any boundary of a Darkness effect is visible, let the complete effect
    own its presentation footprint. This removes the old black-hex mosaic under
    the radial volume without granting gameplay visibility through the effect.
  */
  return darknessEffects().some(effect=>
    areaEffectContains(effect,x,y) &&
    r222DarknessEffectPresentationVisible(effect)
  );
}

function r222DarknessOpacityFactor(effect){
  const total=
    Math.max(
      1,
      Number(effect?.cells?.length)||1
    );

  const active=
    r222DarknessActiveCells(effect)
      .length;

  return Math.max(
    0,
    Math.min(
      1,
      active/total
    )
  );
}


/*
  Preserve R220's addAreaEffect behavior while attaching presentation metadata
  to new Darkness effects.
*/
const r222BaseAddAreaEffect=AdventurePartyCombatServices.current('addAreaEffect');

AdventurePartyCombatServices.register('addAreaEffect','r222-perception-darkness-volume.js:1106:addAreaEffect',function(effect){
  if(
    effect?.type==="darkness" &&
    Array.isArray(effect.cells) &&
    effect.cells.length
  ){
    const center=
      r222DarknessCenter(effect);

    effect.visualRadiusFeet=
      Number(effect.visualRadiusFeet)||15;

    effect.visualRadiusHexes=
      Number(effect.visualRadiusHexes)||1.5;

    if(center){
      effect.presentationCenter={
        x:center.x,
        y:center.y
      };
    }
  }

  return r222BaseAddAreaEffect(effect);
});


function r222FillRadialEllipse(
  targetCtx,
  centerX,
  centerY,
  radiusX,
  yScale,
  stops
){
  targetCtx.save();
  targetCtx.translate(
    centerX,
    centerY
  );
  targetCtx.scale(
    1,
    yScale
  );

  const gradient=
    targetCtx.createRadialGradient(
      0,
      0,
      0,
      0,
      0,
      radiusX
    );

  for(const stop of stops){
    gradient.addColorStop(
      stop.at,
      stop.color
    );
  }

  targetCtx.fillStyle=gradient;
  targetCtx.beginPath();
  targetCtx.arc(
    0,
    0,
    radiusX,
    0,
    Math.PI*2
  );
  targetCtx.fill();

  targetCtx.restore();
}

function r222DrawDarknessGround(effect){
  if(
    !r222DarknessEffectPresentationVisible(effect)
  ){
    return;
  }

  const center=
    r222DarknessCenter(effect);

  if(!center) return;

  const c=
    hexCenter(
      center.x,
      center.y
    );

  const factor=
    r222DarknessOpacityFactor(effect);

  if(factor<=0) return;

  const radius=
    HEX_W*
    Math.max(
      1.35,
      Number(effect.visualRadiusHexes)||1.5
    );

  r222FillRadialEllipse(
    ctx,
    c.x,
    c.y+5,
    radius,
    0.42,
    [
      {
        at:0,
        color:`rgba(0,0,8,${0.72*factor})`
      },
      {
        at:0.56,
        color:`rgba(2,1,12,${0.58*factor})`
      },
      {
        at:0.82,
        color:`rgba(8,5,20,${0.28*factor})`
      },
      {
        at:1,
        color:"rgba(12,8,24,0)"
      }
    ]
  );
}

function r222DrawDarknessVolume(effect){
  if(
    !r222DarknessEffectPresentationVisible(effect)
  ){
    return;
  }

  const center=
    r222DarknessCenter(effect);

  if(!center) return;

  const c=
    hexCenter(
      center.x,
      center.y
    );

  const factor=
    r222DarknessOpacityFactor(effect);

  if(factor<=0) return;

  const radius=
    HEX_W*
    Math.max(
      1.35,
      Number(effect.visualRadiusHexes)||1.5
    );

  /*
    Main projected sphere. The slightly vertical ellipse reads as a volume in
    the isometric scene instead of a floor decal. The feathered edge avoids any
    hex-shaped or hard circular boundary.
  */
  r222FillRadialEllipse(
    ctx,
    c.x,
    c.y-radius*0.28,
    radius,
    0.78,
    [
      {
        at:0,
        color:`rgba(0,0,5,${0.96*factor})`
      },
      {
        at:0.42,
        color:`rgba(1,0,8,${0.91*factor})`
      },
      {
        at:0.68,
        color:`rgba(5,2,14,${0.77*factor})`
      },
      {
        at:0.86,
        color:`rgba(11,6,24,${0.42*factor})`
      },
      {
        at:1,
        color:"rgba(18,10,30,0)"
      }
    ]
  );

  /*
    A softer upper bloom makes the volume feel spherical rather than like one
    dark projected ellipse.
  */
  r222FillRadialEllipse(
    ctx,
    c.x-radius*0.08,
    c.y-radius*0.68,
    radius*0.68,
    0.70,
    [
      {
        at:0,
        color:`rgba(1,0,8,${0.62*factor})`
      },
      {
        at:0.62,
        color:`rgba(5,2,16,${0.34*factor})`
      },
      {
        at:1,
        color:"rgba(12,8,24,0)"
      }
    ]
  );
}


/* ============================================================
   AREA-EFFECT DRAWING WITHOUT DARKNESS HEX FILLS
   ============================================================ */

AdventurePartyCombatServices.register('drawSpellAreaEffects','r222-perception-darkness-volume.js:1336:drawSpellAreaEffects',function(){
  if(!game?.areaEffects?.length) return;

  for(const effect of game.areaEffects){
    if(
      ![
        "grease",
        "darkness",
        "web",
        "flaming-sphere"
      ].includes(effect.type)
    ){
      continue;
    }

    if(effect.type==="darkness"){
      /*
        Ground presence is radial now. Do not paint the seven logical cells as
        black polygons.
      */
      r222DrawDarknessGround(effect);
      continue;
    }

    for(const cell of effect.cells || []){
      if(!inside(cell.x,cell.y)) continue;

      const top=
        hexScreenVertices(
          cell.x,
          cell.y
        );

      const center=
        hexCenter(
          cell.x,
          cell.y
        );

      if(effect.type==="grease"){
        polygonPath(top);
        ctx.fillStyle=
          "rgba(164,150,75,0.32)";
        ctx.fill();
        ctx.strokeStyle=
          "rgba(230,214,120,0.85)";
        ctx.lineWidth=2;
        ctx.stroke();
        continue;
      }

      if(effect.type==="web"){
        drawWebSilk(effect,cell,top);
        continue;
      }

      if(effect.type==="flaming-sphere"){
        const pulse=
          1+
          0.10*
          Math.sin(
            performance.now()*0.012
          );

        ctx.save();
        ctx.globalAlpha=0.94;
        ctx.fillStyle=
          "rgba(255,94,12,0.92)";
        ctx.beginPath();
        ctx.arc(
          center.x,
          center.y-9,
          9*pulse,
          0,
          Math.PI*2
        );
        ctx.fill();

        ctx.fillStyle=
          "rgba(255,211,58,0.92)";
        ctx.beginPath();
        ctx.arc(
          center.x,
          center.y-11,
          5.5*pulse,
          0,
          Math.PI*2
        );
        ctx.fill();

        ctx.strokeStyle=
          "rgba(75,20,3,0.95)";
        ctx.lineWidth=2;
        ctx.beginPath();
        ctx.arc(
          center.x,
          center.y-9,
          10*pulse,
          0,
          Math.PI*2
        );
        ctx.stroke();
        ctx.restore();
      }
    }
  }
});


/* ============================================================
   LOS MASK: DARKNESS VISUAL VOLUME OWNS ITS OWN CELLS
   ============================================================ */

AdventurePartyCombatServices.register('drawWallTestLineOfSightMask','r222-perception-darkness-volume.js:1449:drawWallTestLineOfSightMask',function(){
  if(!game) return;

  const architecturalMode=
    game.condition==="wall";

  if(
    !architecturalMode &&
    !hasActiveObscuringLosVolume()
  ){
    return;
  }

  const observers=
    friendlyVisibilityObservers();

  if(!observers.length) return;

  const observerEntries=
    observers
      .map(observer=>({
        observer,
        context:
          architecturalMode
            ? observerVisibilityContext(observer)
            : null
      }))
      .filter(entry=>
        !architecturalMode ||
        !!entry.context
      );

  if(!observerEntries.length) return;

  const maskCanvas=
    drawWallTestLineOfSightMask.maskCanvas ||
    (
      drawWallTestLineOfSightMask.maskCanvas=
        document.createElement("canvas")
    );

  if(
    maskCanvas.width!==canvas.width ||
    maskCanvas.height!==canvas.height
  ){
    maskCanvas.width=canvas.width;
    maskCanvas.height=canvas.height;
  }

  const maskCtx=
    maskCanvas.getContext("2d");

  maskCtx.clearRect(
    0,
    0,
    maskCanvas.width,
    maskCanvas.height
  );

  maskCtx.globalCompositeOperation=
    "source-over";

  maskCtx.fillStyle=
    "rgba(0,0,0,0.70)";

  maskCtx.fillRect(
    0,
    0,
    maskCanvas.width,
    maskCanvas.height
  );

  maskCtx.globalCompositeOperation=
    "destination-out";

  maskCtx.fillStyle=
    "rgba(0,0,0,1)";

  for(const tile of visibleHexes()){
    const visible=
      observerEntries.some(entry=>
        isHexVisibleFromObserver(
          entry.observer,
          tile.x,
          tile.y,
          entry.context
        )
      );

    /*
      Gameplay still says a Darkness cell is opaque. Presentation lets the
      radial magical volume represent that cell instead of the generic 70%
      hex-shaped LOS blackout.
    */
    const darknessOwnsPresentation=
      hasEffectiveDarknessAtHex(
        tile.x,
        tile.y
      ) &&
      r222DarknessCellPresentationVisible(
        tile.x,
        tile.y
      );

    const vertices=
      hexScreenVertices(
        tile.x,
        tile.y
      );

    if(
      visible ||
      darknessOwnsPresentation
    ){
      maskCtx.beginPath();
      maskCtx.moveTo(
        vertices[0].x,
        vertices[0].y
      );

      for(let i=1;i<vertices.length;i++){
        maskCtx.lineTo(
          vertices[i].x,
          vertices[i].y
        );
      }

      maskCtx.closePath();
      maskCtx.fill();
      continue;
    }

    if(
      !architecturalMode ||
      !isArchitecturalBlockedHex(
        tile.x,
        tile.y
      )
    ){
      continue;
    }

    maskCtx.save();

    maskCtx.beginPath();
    maskCtx.moveTo(
      vertices[0].x,
      vertices[0].y
    );

    for(let i=1;i<vertices.length;i++){
      maskCtx.lineTo(
        vertices[i].x,
        vertices[i].y
      );
    }

    maskCtx.closePath();
    maskCtx.clip();

    for(const entry of observerEntries){
      if(
        obscuringVolumeBlocksLineBetweenHexes(
          entry.observer,
          tile
        )
      ){
        continue;
      }

      const visiblePolygon=
        entry.context.polygon.map(point=>
          screenPointForWorld(point)
        );

      if(
        tracePolygonOnContext(
          maskCtx,
          visiblePolygon
        )
      ){
        maskCtx.fill();
      }
    }

    maskCtx.restore();
  }

  maskCtx.globalCompositeOperation=
    "source-over";

  ctx.save();
  ctx.globalCompositeOperation=
    "source-over";

  ctx.drawImage(
    maskCanvas,
    0,
    0
  );

  ctx.restore();
});


/*
  The normal post-LOS foreground pass repaints walls/fog/units. Draw Darkness
  after that pass so it actually obscures creatures inside its volume rather
  than sitting underneath their sprites.
*/
const r222BaseDrawVisibleArchitecturalWallsOverLOS=AdventurePartyCombatServices.current('drawVisibleArchitecturalWallsOverLOS');

AdventurePartyCombatServices.register('drawVisibleArchitecturalWallsOverLOS','r222-perception-darkness-volume.js:1662:drawVisibleArchitecturalWallsOverLOS',function(){
  r222BaseDrawVisibleArchitecturalWallsOverLOS();

  for(const effect of game?.areaEffects || []){
    if(effect?.type!=="darkness") continue;
    r222DrawDarknessVolume(effect);
  }
});


/* Public diagnostic hook for perception debugging. */
window.AdventurePartyPerception={
  state:r222PerceptionState,
  currentlyVisible:r222UnitCurrentlyVisible
};
