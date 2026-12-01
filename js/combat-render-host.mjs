import {readBrowserRenderEnvironment} from './combat-render-environment.mjs';
// Browser services are injected at renderer creation; rendering owns no DOM policy.
import {TextureLoader} from '../assets/vendor/three/three.module.min.js';
export function createRenderCanvas(width=1,height=1){
 const canvas=document.createElement('canvas');canvas.width=width;canvas.height=height;return canvas;
}
export function loadRenderTexture(url,onLoad){return new TextureLoader().load(url,onLoad);}
export function createBrowserRenderHost(canvas){
 return {
  captureEnvironment:readBrowserRenderEnvironment,
  createCanvas:createRenderCanvas,
  loadTexture:loadRenderTexture,
  requestDraw:()=>globalThis.draw?.(),
  publishUnitTriangles:count=>{document.documentElement.dataset.directUnitTriangles=String(count);},
  publishDiagnostic:(name,value)=>{canvas.dataset[name]=value;},
 };
}
