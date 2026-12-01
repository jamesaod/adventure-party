// Lifetime of temporary combat registrations, separate from authored Studio assets.
// Pruning releases registry references; shared model resources keep their existing ownership.
const temporaryCombatAppearances=new Map(),temporaryCombatSpriteAssets=new Map();
function temporaryCombatSpriteAsset(id){return temporaryCombatSpriteAssets.get(id)||null;}
function releaseTemporaryCombatSpriteAssets(item){for(const asset of item?.assets||[])if(temporaryCombatSpriteAssets.get(asset.id)===asset)temporaryCombatSpriteAssets.delete(asset.id);}
function trackTemporaryCombatAppearance(id,assets){
 releaseTemporaryCombatSpriteAssets(temporaryCombatAppearances.get(id));
 const record=registeredStudioSpriteSets.get(id);
 temporaryCombatAppearances.delete(id);
 if(record?.temporary){
  for(const asset of assets)temporaryCombatSpriteAssets.set(asset.id,asset);
  temporaryCombatAppearances.set(id,{record,pose:UNIT_POSE_DEFINITIONS[id],assets});
 }
}
function pruneTemporaryCombatAppearances(keepIds=[]){
 const protectedIds=new Set([selectedStudioSpriteSetId,...selectedStudioPlayerSpriteSets.values(),...defaultStudioPlayerSpriteSets.values()]);
 // Do not filter by alive: a corpse still renders its equipped appearance.
 for(const unit of game?[game.player,...(game.allies||[]),...(game.enemies||[])]:[]){
  if(unit){protectedIds.add(unit.spriteSetId);protectedIds.add(unit.dynamicAppearanceSpriteSetId);}
 }
 for(const id of keepIds){const item=temporaryCombatAppearances.get(id);if(item){temporaryCombatAppearances.delete(id);temporaryCombatAppearances.set(id,item);}}
 const unused=[];
 for(const [id,item] of temporaryCombatAppearances){
  if(registeredStudioSpriteSets.get(id)!==item.record){releaseTemporaryCombatSpriteAssets(item);temporaryCombatAppearances.delete(id);continue;}
  if(!protectedIds.has(id))unused.push(id);
 }
 for(const id of unused.slice(0,Math.max(0,unused.length-24))){
  const item=temporaryCombatAppearances.get(id);
  if(UNIT_POSE_DEFINITIONS[id]===item.pose)delete UNIT_POSE_DEFINITIONS[id];
  releaseTemporaryCombatSpriteAssets(item);
  registeredStudioSpriteSets.delete(id);temporaryCombatAppearances.delete(id);
 }
}
