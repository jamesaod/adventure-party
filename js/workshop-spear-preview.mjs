import {workshopSpearWielding} from './spear-wielding.mjs';
import {animationAttackType} from './workshop-animation-browser.mjs';
// Authoring previews follow the selected action; combat still follows equipped hands.
export function spearPreviewHands(equipment,clip,slot=null){
 const wielding=workshopSpearWielding(equipment);
 if(wielding?.handsRequired===1||['off','shield'].some(k=>equipment?.[k]&&equipment[k]!=='none'))return 1;
 const profile=slot?.replace(/-(idle|move)$/,'');
 if(['one-handed-thrust','one-handed-swing','one-handed-shield','dual-wield','throw','throw-long-objects'].includes(profile))return 1;
 if(['two-handed-spear','two-handed-thrust','two-handed-swing','polearm'].includes(profile))return 2;
 if(clip){const type=animationAttackType(clip);if(['one-hand','shield','dual','throw','bow','crossbow','spell','punch','kick'].includes(type))return 1;if(['two-hand','polearm'].includes(type))return 2;}
 return wielding?.handsRequired;
}
