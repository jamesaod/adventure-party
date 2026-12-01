import {ACTION_PROFILE_CATALOG} from './action-profile-catalog.mjs';
// The old stab profile remains readable by legacy Studio pose libraries.
export const WEAPON_ACTIONS=[...ACTION_PROFILE_CATALOG.values()].filter(p=>!['spell-casting','two-handed-thrust'].includes(p.id)).map(p=>[p.id,p.label]);
WEAPON_ACTIONS.splice(1,0,['flail','Flail'],['one-handed-shield','One-Handed Weapon + Shield']);
export const isIdleSlot=slot=>slot==='idle'||slot.endsWith('-idle');
export const isMoveSlot=slot=>slot==='move'||slot.endsWith('-move');
export const canonicalWeaponProfile=id=>id==='two-handed-thrust'?'two-handed-spear':id;
