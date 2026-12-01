
// Bounded diagnostic observation; no gameplay state or timer ownership changes.
{
 const d=globalThis.adventurePartyDiagnostics;
 if(d){
  d.setContext(()=>({screen:currentScreen,round:game?.round,active:game?.active,rotation:battlefieldRotation,zoom:battlefieldZoom,walking:!!globalThis.adventurePartyWalkBusy,quickCommand:{running:quickCommandRunning,unit:quickCommandUnitId},units:allUnits().slice(0,128).map(u=>({id:u.id,x:u.x,y:u.y,alive:u.alive,fled:u.fled,controller:u.controller,heightInches:u.heightInches,facingHex:u.facingHex})),snow:{intensity:globalThis.adventurePartySnow?.intensity,paused:globalThis.adventurePartySnow?.paused},workers:[...(globalThis.adventurePartyWorkerPerformance||[])].map(w=>({name:w.name,state:w.state,error:w.error})),performance:globalThis.adventurePartyCombatPerformance?.snapshot()?.framePacing}));
  const detail=args=>({unit:args[0]?.id||args[0]?.name,from:args[0]&&{x:args[0].x,y:args[0].y},to:args[1]&&{x:args[1].x,y:args[1].y}});
  const sync=(name,fn)=>function(...args){const end=d.begin(name,detail(args));try{const result=fn.apply(this,args);end();if(name==='quick-target')d.checkpoint?.('quick-complete',{target:result?.target?.id,points:result?.path?.length||0});return result;}catch(e){end(e);throw e;}};
  const asyncCall=(name,fn)=>async function(...args){const end=d.begin(name,detail(args));try{const result=await fn.apply(this,args);end();return result;}catch(e){end(e);throw e;}};
  searchRotatingFootprintPath=sync('pathfinding',searchRotatingFootprintPath);
  chooseQuickCommandTarget=sync('quick-target',chooseQuickCommandTarget);
  presentWalkTestStep=asyncCall('movement',presentWalkTestStep);
  startCombatSession=asyncCall('combat-start',startCombatSession);
  animateArrowProjectile=asyncCall('arrow-flight',animateArrowProjectile);
 }
}
