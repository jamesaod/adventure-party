import * as THREE from '../assets/vendor/three/three.module.min.js';
import {combatRenderBackend} from './combat-render-backend.mjs';

// The existing tree owner retains its scene, snapshot caches and render order.
export async function createCombatTreeRenderer({backend=combatRenderBackend(globalThis.location?.search||'')}={}){
 if(backend==='webgl'){
  const renderer=new THREE.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer:true});
  return {renderer,subscribeLost:()=>()=>{},dispose:()=>renderer.dispose()};
 }
 if(backend!=='webgpu')throw Error('Unknown tree backend: '+backend);
 const {createNativeCombatDevice}=await import('./combat-webgpu.mjs');
 const native=await createNativeCombatDevice(document.createElement('canvas'),{antialias:true});
 native.renderer.combatTreeCapture=true;
 native.renderer.autoClear=true;
 return native;
}
