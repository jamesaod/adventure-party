// Only the values consumed by Workshop clip selection cross this boundary.
// Do not copy authored clips, models, effects, callbacks or the whole inventory.
export function captureWorkshopActorState(entity){
 if(entity==null)return entity;
 return {
  alive:entity.alive,deathPresentationStartedAt:entity.deathPresentationStartedAt,
  fallingPoseStartedAt:entity.fallingPoseStartedAt,castingPoseStartedAt:entity.castingPoseStartedAt,
  poseStartedAt:entity.poseStartedAt,giantClubProneDeath:entity.giantClubProneDeath,
  treeHauler:!!entity.treeHauler,carriedTreeLog:!!entity.carriedTreeLog,r230CastingToken:!!entity.r230CastingToken,
  inventory:(entity.inventory||[]).map(item=>({equipped:item.equipped,slot:item.slot,
   startingLocation:item.startingLocation,catalogItemId:item.catalogItemId,catalogWeaponId:item.catalogWeaponId,
   appearanceId:item.appearanceId,id:item.id,weaponPoseProfileId:item.weaponPoseProfileId,type:item.type,
   rules:item.rules?{catalogWeaponId:item.rules.catalogWeaponId}:undefined}))
 };
}
