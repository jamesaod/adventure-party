// All controllers share this adapter. Rules remain the same synchronous authorities.
let combatNavigationPlannerModule=null,combatNavigationPlanner=null,combatNavigationPlannerSession=null;
function releaseCombatNavigationPlanner(){combatNavigationPlanner?.dispose();combatNavigationPlanner=null;combatNavigationPlannerSession=null;}
addEventListener('pagehide',event=>{if(!event.persisted)releaseCombatNavigationPlanner();});
function combatNavigationWorldStamp(){
 return JSON.stringify([game?.active,game?.round,game?.turnIndex,game?.over,game?.treeFallRevision,combatWaterRevision(),
  allUnits().map(u=>[u.id,u.x,u.y,u.facingHex,u.facing,u.alive,u.fled,u.hp,u.faction,u.controller,u.turnMoves,u.move,u.heightInches,u.effects,u.weapon,u.rangedWeapon,u.hidden]),
  game?.areaEffects,game?.boulders?.map(b=>[b.id,b.x,b.y,b.state,b.reservedBy]),
  treeFallEntries().map(({state})=>[state.startedAt,state.logTaken,oakDebrisSettled(state)])]);
}
async function runCombatNavigationPlan(unit,spec,evaluate,extraValid=()=>true){
 const session=game,walls=architecturalWalls,spaces=architecturalSpaces,stamp=combatNavigationWorldStamp();
 const valid=()=>game===session&&!session.over&&unit.alive&&!unit.fled&&architecturalWalls===walls&&architecturalSpaces===spaces&&extraValid()&&combatNavigationWorldStamp()===stamp;
 if(!combatNavigationPlannerModule)combatNavigationPlannerModule=import('./combat-navigation-planner-client.mjs');
 const module=await combatNavigationPlannerModule;if(!valid())return null;
 if(combatNavigationPlannerSession!==session){releaseCombatNavigationPlanner();combatNavigationPlannerSession=session;combatNavigationPlanner=module.createNavigationPlanner();}
 globalThis.adventurePartyDiagnostics?.checkpoint?.('navigation-plan-start',{unit:unit.id,candidates:spec.candidates.length});
 const result=await combatNavigationPlanner.run(spec,query=>withCombatWaterQueryCache(()=>evaluate(query)),valid);
 globalThis.adventurePartyDiagnostics?.checkpoint?.('navigation-plan-end',{unit:unit.id,cancelled:!result,queries:combatNavigationPlanner?.stats.queries,error:combatNavigationPlanner?.stats.error});
 return result;
}
function combatNavigationRules(unit,{mode='pose',goal=null,score=null,heuristic=null}={}){
 const rotates=unitFootprintDefinition(unit).rotates;
 return ({node,expand})=>{
  const proxy=mode==='pose'?{...unit,...node}:node,match=goal?.(proxy);
  const result={goal:!!match,edges:[]};if(match)return result;
  if(score)result.score=score(proxy);
  if(!expand)return result;
  for(let facing=0;facing<HEX_DIRS.length;facing++){
   const dir=HEX_DIRS[facing],next={x:node.x+dir.x,y:node.y+dir.y};
   if(mode==='pose')next.facingHex=rotates?facing:node.facingHex;
   if(mode!=='pose'&&!inside(next.x,next.y))continue;
   if(mode==='pose'?unitTransitionBlocked(unit,node,next,facing):r222PlanningTransitionBlocked(unit,node,next))continue;
   const steps=combatWaterStepCost(unit,node,next,mode==='pose'?facing:null);
   result.edges.push({node:next,steps,cost:mode==='pose'?steps:r220MobStepCost(unit,next,node),heuristic:heuristic?.(next)||0});
  }
  return result;
 };
}
async function searchRotatingFootprintPathAsyncOnce(unit,start,{goal=null,score=null,maxSteps=Infinity}={}){
 let value=null;
 const evaluate=combatNavigationRules(unit,{goal:goal?p=>{const match=goal(p);if(match)value=match;return match;}:null,score});
 const result=await runCombatNavigationPlan(unit,{single:true,mode:'pose',start:{x:start.x,y:start.y,facingHex:facingDirectionIndex(unit)},maxSteps,candidates:[{index:0,rank:[]}]},evaluate);
 return result?{path:result.found.path,value:result.found.value?value:null}:null;
}
function combatNavigationAdjacentRule(unit,target,point){
 if(unit.controller!=='mob')return combatNavigationRules(unit,{goal:p=>canMeleeReach(p,target)});
 const visible=r220MobCanSeeUnit(unit,target),goalPoint=point||target;
 return combatNavigationRules(unit,{mode:'weighted',goal:n=>visible?canMeleeReach({...unit,x:n.x,y:n.y},target):hexDistance(n,goalPoint)===1&&!architecturalWallBlocksStep(n,goalPoint),heuristic:n=>Math.max(0,hexDistance(n,goalPoint)-1)});
}
async function chooseCombatNavigationTargetOnce(unit,{quick=false,forced=null}={}){
 let entries;
 if(quick)entries=activeEnemies().filter(t=>unitVisibleToObserver(unit,t)).map(target=>({target,rank:[hexDistance(unit,target),target.hp,target.id],reachable:canMeleeReach(unit,target)}));
 else if(forced){
  const point=r220PursuitPointForTarget(unit,forced);
  if(!point)return {target:forced,path:canMeleeReach(unit,forced)?[{x:unit.x,y:unit.y}]:null,reachable:true,nearest:forced};
  entries=[{...point,target:forced,visible:r220MobCanSeeUnit(unit,forced),rank:[],reachable:canMeleeReach(unit,forced)}];
 }
 else{r220RefreshCurrentCellHazardExperience(unit);entries=r220KnownTargetEntries(unit).map(e=>({...e,rank:[-Number(e.visible),-e.confidence,hexDistance(unit,e),e.target.id],reachable:canMeleeAttackTarget(unit,e.target)}));}
 const evaluators=entries.map(e=>combatNavigationAdjacentRule(unit,e.target,e));
 const token=typeof quickCommandGeneration==='undefined'?null:quickCommandGeneration;
 const result=await runCombatNavigationPlan(unit,{positionOnly:true,mode:unit.controller==='mob'?'weighted':'pose',start:{x:unit.x,y:unit.y,facingHex:facingDirectionIndex(unit)},candidates:entries.map((e,index)=>({index,rank:e.rank,reachable:e.reachable}))},q=>evaluators[q.candidate](q),()=>!quick||quickCommandGeneration===token);
 if(!result)return null;
 const selected=entries[result.candidate??result.nearest],nearest=entries[result.nearest]?.target||null;
 const reachable=result.candidate!==null;
 let path=reachable?(result.found?.path||[{x:unit.x,y:unit.y}]):null;
 if(quick&&selected?.reachable)path=[{x:unit.x,y:unit.y}];
 return {target:selected?.target||null,path,reachable:forced?true:reachable,nearest,memoryPursuit:selected?!selected.visible:false,...(selected?{knownPoint:{x:selected.x,y:selected.y}}:{})};
}
async function pathToClosestReachableAsyncOnce(start,target,unit,maxSteps){
 if(unit.controller!=='mob'){
  // Preserve the legacy nonrotating closest-position policy: its budget counts hexes.
  if(!unitFootprintDefinition(unit).rotates){
   const distance=n=>approachDistanceAt(unit,n.x,n.y,target);
   const evaluate=({node})=>({score:distance(node),edges:HEX_DIRS.map(d=>({x:node.x+d.x,y:node.y+d.y})).filter(n=>!unitTransitionBlocked(unit,node,n)).map(n=>({node:n,distance:distance(n)}))});
   const result=await runCombatNavigationPlan(unit,{positionOnly:true,single:true,mode:'hexClosest',start:{x:start.x,y:start.y},maxSteps,candidates:[{index:0,rank:[]}]},evaluate);return result?.found?.path||null;
  }
  const result=await searchRotatingFootprintPathAsync(unit,start,{score:p=>approachDistanceAt(p,p.x,p.y,target),maxSteps});return result?.path||null;
 }
 const point=r220PursuitPointForTarget(unit,target);if(!point)return [{x:start.x,y:start.y}];
 const routeResult=await runCombatNavigationPlan(unit,{positionOnly:true,single:true,mode:'weighted',start:{x:unit.x,y:unit.y},candidates:[{index:0,rank:[]}]},combatNavigationAdjacentRule(unit,target,point));
 if(!routeResult)return null;
 const route=routeResult.found?.path;
 if(route?.length>1){const prefix=[route[0]],budget=Math.max(0,maxSteps??unit.move??0);let spent=0;
  for(let i=1;i<route.length;i++){const cost=combatWaterStepCost(unit,route[i-1],route[i]);if(!Number.isFinite(cost)||spent+cost>budget)break;spent+=cost;prefix.push(route[i]);}return prefix;
 }
 const evaluate=combatNavigationRules(unit,{mode:'closest',score:n=>(point.visible?approachDistanceAt(unit,n.x,n.y,target):Math.max(0,hexDistance(n,point)-1))*12});
 const result=await runCombatNavigationPlan(unit,{positionOnly:true,single:true,mode:'closest',start:{x:start.x,y:start.y},maxSteps:Math.max(0,Number(maxSteps)||0),candidates:[{index:0,rank:[]}]},evaluate);
 return result?.found?.path||null;
}
async function pathToNearestRangedFiringHexAsyncOnce(unit,{avoidThreatened=true}={}){
 if(!unit.alive||unit.fled||!unit.rangedWeapon)return null;
 if(unit.controller!=='mob'){
  const result=await searchRotatingFootprintPathAsync(unit,unit,{goal:p=>!(avoidThreatened&&rangedAiPositionThreatened(p,p))&&bestRangedAiTargetFrom(p,p)});
  if(!result)return {cancelled:true};if(!result.value)return null;
  const end=result.path[result.path.length-1];return {path:result.path,target:result.value,firingHex:{x:end.x,y:end.y},distance:unitDistance({...unit,...end},result.value)};
 }
 const known=r220KnownTargetEntries(unit);if(!known.length)return null;
 const evaluate=combatNavigationRules(unit,{mode:'weighted',goal:n=>!(avoidThreatened&&rangedAiPositionThreatened(unit,n))&&known.some(e=>!!r220RangedLaneToKnownPoint(unit,n,e)),heuristic:n=>Math.min(...known.map(e=>hexDistance(n,e)))});
 const result=await runCombatNavigationPlan(unit,{positionOnly:true,single:true,mode:'weighted',start:{x:unit.x,y:unit.y},candidates:[{index:0,rank:[]}]},evaluate);
 if(!result)return {cancelled:true};if(!result.found)return null;
 const found=result.found,matched=known.find(e=>!!r220RangedLaneToKnownPoint(unit,found.node,e))||known[0];
 return {path:found.path,target:matched.target,firingHex:{x:found.node.x,y:found.node.y},distance:hexDistance(found.node,matched),memoryWatch:!matched.visible};
}
// A changed battlefield restarts only planning, never the unit's already-performed actions.
async function retryCombatNavigation(unit,operation,cancelled=result=>result===null){
 const session=game,active=game?.active,round=game?.round,turn=game?.turnIndex,quick=typeof quickCommandGeneration==='undefined'?null:quickCommandGeneration;
 for(let attempt=0;attempt<3;attempt++){
  const result=await operation();if(!cancelled(result))return result;
  if(game!==session||game?.over||game?.active!==active||game?.round!==round||game?.turnIndex!==turn||!unit.alive||unit.fled||(typeof quickCommandGeneration!=='undefined'&&quickCommandGeneration!==quick))return result;
  if(attempt<2)await new Promise(resolve=>setTimeout(resolve,16));
 }
 throw new Error('Navigation planning cancelled repeatedly because the battlefield changed');
}
function searchRotatingFootprintPathAsync(unit,...args){return retryCombatNavigation(unit,()=>searchRotatingFootprintPathAsyncOnce(unit,...args));}
function chooseCombatNavigationTarget(unit,...args){return retryCombatNavigation(unit,()=>chooseCombatNavigationTargetOnce(unit,...args));}
function pathToClosestReachableAsync(start,target,unit,...args){return retryCombatNavigation(unit,()=>pathToClosestReachableAsyncOnce(start,target,unit,...args));}
function pathToNearestRangedFiringHexAsync(unit,...args){return retryCombatNavigation(unit,()=>pathToNearestRangedFiringHexAsyncOnce(unit,...args),result=>result?.cancelled===true);}
