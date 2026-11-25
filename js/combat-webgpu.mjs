import {installNativeTreeShadows} from './combat-webgpu-tree-shadows.mjs';
import {createNativeGpuPerformance} from './combat-webgpu-performance.mjs';
import {createUnitBurnMaterial,createBurnSmokeMaterial,createFireballShapeMaterial,createFireballBlurMaterial,createFireballResolveMaterial} from './combat-webgpu-effects.mjs';
import {installNativeTreeMaterials} from './combat-webgpu-tree-material.mjs';
import {installNativeUnitMaterials} from './combat-webgpu-unit-material.mjs';
import {createSurfaceMaterial} from './combat-webgpu-surface.mjs';
import {createPuddleParticleMaterial} from './combat-webgpu-puddle-material.mjs';
import {createProjectedShadowMaterial,createProjectedShadowResolveMaterial} from './combat-webgpu-shadows.mjs';
import {createSnowCopyMaterial,createSnowMeltMaterial,createSnowBankMaterial,createSnowFootprintMaterial,createSnowCorpseCutMaterial,createSnowDepositMaterial,createSnowFlakeMaterial,createCombatPointQuads} from './combat-webgpu-snow-materials.mjs';
import {createModelResolveMaterial} from './combat-webgpu-model-resolve.mjs';
import {createLeafLandingMaterial,createCoverDepthMaterial} from './combat-webgpu-cover-masks.mjs';
import {createGroundCoverMaterial} from './combat-webgpu-ground-cover.mjs';
import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {createRasterMaterial,createOutlineMaterial} from './combat-webgpu-materials.mjs';

// Migration must never silently discard shader patches or render via WebGL.
export const pendingCombatGpuPorts=Object.freeze([
 'real-asset tree self-shadow validation',
 'foliage cutout, model capture and remaining shader parity fixes',
 'full-scene action and lifecycle validation'
]);

export async function createNativeCombatDevice(canvas,{gpu=globalThis.navigator?.gpu,onLost=()=>{},displayPasses=true,antialias=false}={}){
 if(!gpu)throw Error('Native WebGPU is unavailable in this browser.');
 const adapter=await gpu.requestAdapter({powerPreference:'high-performance'});
 if(!adapter)throw Error('No native WebGPU adapter is available.');
 const device=await adapter.requestDevice({requiredFeatures:adapter.features.has('timestamp-query')?['timestamp-query']:[]});
 const renderer=new THREE.WebGPURenderer({canvas,device,antialias});
 // r180 otherwise installs an automatic WebGL fallback. A failed port must fail.
 renderer._getFallback=null;
 // Loss is reported by this owner below; normal device destruction is not an error.
 renderer.onDeviceLost=()=>{renderer._isDeviceLost=true;};
 // Combat already resolves display RGB in its existing ordered passes. r180
 // otherwise adds a final tone-map/color conversion and changes every pass.
 if(displayPasses)renderer._getFrameBufferTarget=()=>null;
 try{await renderer.init();if(!renderer.backend.isWebGPUBackend)throw Error('Combat requires the native WebGPU backend.');}
 catch(error){renderer.dispose();device.destroy();throw error;}
 const performance=createNativeGpuPerformance(renderer,device);
 const disposeUnitMaterials=installNativeUnitMaterials(renderer);
 const disposeTreeMaterials=installNativeTreeMaterials(renderer);
 const treeShadows=installNativeTreeShadows(renderer);
 renderer.combatPoints=createCombatPointQuads;
 renderer.combatSurfaceInterleaved=true;
 renderer.combatMaterials={unitBurn:createUnitBurnMaterial,burnSmoke:createBurnSmokeMaterial,fireballShape:createFireballShapeMaterial,fireballBlur:createFireballBlurMaterial,fireballResolve:createFireballResolveMaterial,surface:createSurfaceMaterial,puddleParticles:createPuddleParticleMaterial,projectedShadow:createProjectedShadowMaterial,shadowResolve:createProjectedShadowResolveMaterial,snowCopy:createSnowCopyMaterial,snowMelt:createSnowMeltMaterial,snowBank:createSnowBankMaterial,snowFootprint:createSnowFootprintMaterial,snowCorpseCut:createSnowCorpseCutMaterial,snowDeposit:createSnowDepositMaterial,snowFlake:createSnowFlakeMaterial,modelResolve:parameters=>createModelResolveMaterial(parameters.uniforms,renderer),leafLanding:parameters=>createLeafLandingMaterial(parameters.uniforms),coverDepth:createCoverDepthMaterial,groundCover:parameters=>createGroundCoverMaterial(parameters.uniforms)};
 const nativeClearColor=renderer.backend.getClearColor.bind(renderer.backend);
 if(displayPasses)renderer.backend.getClearColor=()=>{const color=nativeClearColor();if(!renderer.getRenderTarget()&&renderer.outputColorSpace===THREE.SRGBColorSpace){const alpha=renderer.alpha?color.a:1;if(alpha>0)color.multiplyScalar(1/alpha).convertLinearToSRGB().multiplyScalar(alpha);}return color;};
 renderer.autoClear=false;renderer.setPixelRatio(1);renderer.outputColorSpace=THREE.SRGBColorSpace;
 renderer.toneMapping=THREE.NoToneMapping;renderer.setClearColor(0x08080c,1);
 const lostListeners=new Set();const reportLost=error=>{onLost(error);for(const listener of lostListeners)listener(error);};
 let disposed=false;
 device.lost.then(info=>{if(!disposed){performance.contextLost();reportLost(new Error(`WebGPU device lost: ${info.message||info.reason}`));}});
 const errors=event=>reportLost(event.error);device.addEventListener('uncapturederror',errors);
 return {renderer,device,performance,treeShadows,subscribeLost(listener){lostListeners.add(listener);return ()=>lostListeners.delete(listener);},backend:'three-webgpu',createRasterMaterial,createOutlineMaterial,
  dispose(){if(disposed)return;disposed=true;device.removeEventListener('uncapturederror',errors);lostListeners.clear();performance.dispose();treeShadows.dispose();disposeTreeMaterials();disposeUnitMaterials();renderer.dispose();device.destroy();}};
}

export async function createCombatRenderer(canvas,raster,options={}){
 const {createCombatRenderer:createSharedCombatRenderer}=await import('./combat-webgl.mjs');
 const renderDevice=await createNativeCombatDevice(canvas);
 // The rare Canvas outline consumer shares the native device, rather than
 // opening a WebGL context. The usual unitOutline path stays in the main owner.
 let outlineRenderer,releaseOutline;
 try{
  const {installLiveOutlineRenderer}=await import('./combat-direct-units.mjs?v=outline-reuse2');
  outlineRenderer=new THREE.WebGPURenderer({device:renderDevice.device,antialias:true});
  outlineRenderer._getFallback=null;outlineRenderer.onDeviceLost=()=>{};
  await outlineRenderer.init();
  releaseOutline=installLiveOutlineRenderer(outlineRenderer);
  const dispose=renderDevice.dispose;
  renderDevice.dispose=()=>{releaseOutline?.();releaseOutline=null;dispose();};
  return createSharedCombatRenderer(canvas,raster,{...options,renderDevice});
 }catch(error){if(!releaseOutline)outlineRenderer?.dispose();renderDevice.dispose();throw error;}
}
