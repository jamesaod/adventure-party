// Visual replacements only: preserve inventory identity, rules and authored names.
export const EQUIPMENT_REPRESENTATION_UPGRADES=Object.freeze({
 'hand-axe':'axe-1','battle-axe':'axe-1',
 'long-sword':'longsword-1','flaming-sword-5':'longsword-1',
 'short-sword':'shortsword-1','spear':'spear-1','spear-2':'spear-1',
 'longbow':'longbow-1','crossbow':'light-crossbow-1'
});
export function upgradeEquipmentRepresentations(catalog){
 for(const [id,target] of Object.entries(EQUIPMENT_REPRESENTATION_UPGRADES)){
  const item=catalog[id],replacement=catalog[target];
  if(!item?.appearance||!replacement?.appearance)throw Error('Missing equipment representation: '+id+' -> '+target);
  const old=item.appearance;
  item.appearance={...structuredClone(replacement.appearance),appearanceId:old.appearanceId,studioId:old.studioId,representationSourceId:target,presetRevision:101,
   ...(old.flameSpan?{flameSpan:structuredClone(old.flameSpan)}:{})};
  item.physical=structuredClone(replacement.physical);
 }
 // The projectile renderer already uses this arrow; keep catalog inspection in sync.
 if(catalog.arrow&&catalog['arrow-1']){catalog.arrow.modelAsset=catalog['arrow-1'].modelAsset;catalog.arrow.runtimeAsset=structuredClone(catalog['arrow-1'].runtimeAsset);catalog.arrow.representationSourceId='arrow-1';}
 return catalog;
}
