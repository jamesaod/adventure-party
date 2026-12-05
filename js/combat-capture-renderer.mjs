import * as THREE from '../assets/vendor/three/three.module.min.js';
import {combatRenderBackend} from './combat-render-backend.mjs';
import {packNativeCaptureRgba} from './combat-capture-rgba.mjs';

// Backend selection changes rendering/readback only; pose capture, palette,
// downsampling and sprite/shadow ownership remain in the existing consumers.
export async function createCombatCaptureRenderer({backend=combatRenderBackend(globalThis.location?.search||''),preserveDrawingBuffer=false}={}){
 if(backend==='webgl'){
  const renderer=new THREE.WebGLRenderer({alpha:true,antialias:true,preserveDrawingBuffer,powerPreference:'high-performance'});
  return {renderer,async readPixels(target,width,height){const pixels=new Uint8Array(width*height*4);renderer.readRenderTargetPixels(target,0,0,width,height,pixels);return pixels;},dispose(){renderer.dispose();}};
 }
 if(backend!=='webgpu')throw Error('Unknown capture backend: '+backend);
 const [{createNativeCombatDevice},TSL]=await Promise.all([import('./combat-webgpu.mjs'),import('../assets/vendor/three-webgpu/three.tsl.min.js')]);
 let failure=null;
 const native=await createNativeCombatDevice(document.createElement('canvas'),{displayPasses:false,antialias:true,onLost:error=>{failure=error;}}),renderer=native.renderer,convert=renderer.library.fromMaterial.bind(renderer.library);
 renderer.library.fromMaterial=source=>{const material=convert(source);if(material&&!source.isNodeMaterial){if(source.isMeshToonMaterial&&source.gradientMap){const setup=material.setupLightingModel.bind(material);material.setupLightingModel=builder=>{const model=setup(builder);model.direct=({lightDirection,lightColor,reflectedLight})=>{const half=TSL.float(.5).div(TSL.textureSize(TSL.texture(source.gradientMap),0).x),uv=TSL.vec2(TSL.clamp(TSL.normalView.dot(lightDirection).mul(.5).add(.5),half,TSL.float(1).sub(half)),.5),ramp=TSL.texture(source.gradientMap,uv).r;reflectedLight.directDiffuse.addAssign(lightColor.mul(ramp).mul(TSL.diffuseColor.rgb).mul(1/Math.PI));};return model;};}const lighting=material.setupLighting.bind(material);material.setupLighting=builder=>{if(builder.camera.isOrthographicCamera)TSL.positionViewDirection.assign(TSL.vec3(0,0,1));return lighting(builder);};}return material;};
 return {renderer,async readPixels(target,width,height){if(failure)throw failure;const pixels=await renderer.readRenderTargetPixelsAsync(target,0,0,width,height);if(failure)throw failure;return packNativeCaptureRgba(pixels,width,height);},dispose(){native.dispose();}};
}
