import * as THREE from '../assets/vendor/three/three.module.min.js';
import {registerHooks} from 'node:module';
import {referenceWeaponFit} from '../js/reference-weapon-fit.mjs';import {orcWeaponFit} from '../js/orc-weapon-fit.mjs';
import {studioWeapon,normalizeEquipment,normalizeOffHandEquipment,STUDIO_OFF_HAND_WEAPONS} from '../js/studio-equipment.mjs';
import {applyHandCalibration,captureHandCalibration} from '../js/mob-workshop-fit-core.mjs';
export {applyHandCalibration,captureHandCalibration,THREE};
export async function baselineFit(draft,bytes,slot,referenceOnly=false){
 const item=draft.equipment[slot];
 if(slot==='off'&&!STUDIO_OFF_HAND_WEAPONS.some(w=>w.id===item))throw Error('Weapon is not eligible for the off hand');
 const weapon=studioWeapon(item);if(!weapon)throw Error('Choose a hand weapon first');
 registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
 const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
 const model=(await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'')).scene;
 const reference=referenceWeaponFit(THREE,model,weapon,slot);
 if(referenceOnly&&!reference)throw Error('Select a supported 1.0 weapon on a model with finger bones.');
 const baseline=reference||orcWeaponFit(draft.model?.id,weapon,slot)||{rightHand:item};
 return (slot==='off'?normalizeOffHandEquipment:normalizeEquipment)(baseline);
}
