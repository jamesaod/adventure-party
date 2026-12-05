import * as THREE from 'three';
import {solarState,weatherSolarState} from './solar-clock.mjs';
import {COMBAT_LIGHTING_DEFAULTS} from './combat-lighting-profile.mjs';
import {prepareDirectMaterial,isShieldSurface} from './combat-direct-units.mjs?v=uniform-sun-preview2';
// Clear noon, outdoor ambient at 100%; same solar and material path as combat.
export function addSunnyCombatLighting(scene){
 const solar=weatherSolarState(solarState(12),{type:'clear',intensity:0}),profile=COMBAT_LIGHTING_DEFAULTS;
 const sky=new THREE.HemisphereLight(0xdce8ff,0x655a43,1.5*.65*solar.sky*profile.sky);
 const sun=new THREE.AmbientLight(0xfff1d7,2.2*solar.daylight*profile.sun);
 scene.add(sky,sun);return {sky,sun};
}
const prepared=new WeakSet();
export function prepareSunnyCombatMaterials(root){
 root?.traverse(object=>{if(!object.isMesh)return;for(const material of [object.material].flat().filter(Boolean)){
  if(prepared.has(material)||material.depthTest===false||!material.color)continue;
  if(isShieldSurface(object))material.userData.combatShieldSurface=true;
  prepareDirectMaterial(material);material.needsUpdate=true;prepared.add(material);
 }});
}
