import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {reference,texture,textureSize,uniformArray,vec2,vec3,vec4,float,min,max,clamp,smoothstep} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {SNOW_LAYER_METRES,SNOW_MAX_METRES} from './combat-snow-depth.mjs';

export const live=(uniforms,name,type)=>reference('value',type,uniforms[name]);
export function liveImage(uniforms,name){
 const fallback=new THREE.DataTexture(new Uint8Array(4),1,1);fallback.needsUpdate=true;
 const source=()=>{const value=uniforms[name]?.value;return value&&(value.image||value.isRenderTargetTexture)?value:fallback;};
 const flip=reference('value','bool',{get value(){return !!source().isRenderTargetTexture;}});
 function node(coordinates){return texture(source(),coordinates).onObjectUpdate(function(){this.value=source();});}
 function sample(coordinates){
  const value=source(),result=node(coordinates),half=vec2(.5).div(textureSize(node(),0));
  // r180 implements nearest sampling with textureLoad. Clamp to texel centres
  // so UV=1 does not become an out-of-range index (WebGL clamps to the edge).
  const y=flip.select(float(1).sub(coordinates.y),coordinates.y);
  result.uvNode=vec2(value.wrapS===THREE.ClampToEdgeWrapping?clamp(coordinates.x,half.x,float(1).sub(half.x)):coordinates.x,value.wrapT===THREE.ClampToEdgeWrapping?clamp(y,half.y,float(1).sub(half.y)):y);
  return result;
 }
 function load(coordinates){const result=node(coordinates).setSampler(false);result.uvNode=vec2(coordinates.x,flip.select(textureSize(node(),0).y.sub(coordinates.y).sub(1),coordinates.y));return result;}
 return {sample,load,size:()=>textureSize(node(),0),dispose:()=>fallback.dispose()};
}
export function liveVec4Array(uniforms,name,count){
 const values=Array.from({length:count},()=>new THREE.Vector4());
 const update=()=>{const source=uniforms[name].value;values.forEach((v,i)=>v.fromArray(source,i*4));};update();
 const node=uniformArray(values,'vec4'),upload=node.update.bind(node);
 node.onObjectUpdate(frame=>{update();upload(frame);});return node;
}
export function liveFloatArray(uniforms,name,count){const values=Array(count).fill(0),update=()=>{for(let i=0;i<count;i++)values[i]=uniforms[name].value[i];};update();const node=uniformArray(values,'float'),upload=node.update.bind(node);node.onObjectUpdate(frame=>{update();upload(frame);});return node;}
export function finishMaterial(material,uniforms,images=[]){
 material.uniforms=uniforms;material.addEventListener('dispose',()=>images.forEach(image=>image.dispose()));return material;
}
export function snowPhysicalDepth(coats){return min(SNOW_MAX_METRES,min(SNOW_MAX_METRES,float(SNOW_LAYER_METRES).mul(smoothstep(.015,.34,coats.r).add(smoothstep(.015,.34,coats.g)).add(clamp(coats.b,0,1)))).add(coats.a.mul(.4572)));}
export function snowSampleDepth(image,coordinates){
 const d=vec2(1).div(image.size());
 return snowPhysicalDepth(image.sample(coordinates)).mul(.5).add(
  snowPhysicalDepth(image.sample(coordinates.add(vec2(d.x,0)))).add(snowPhysicalDepth(image.sample(coordinates.sub(vec2(d.x,0))))).add(snowPhysicalDepth(image.sample(coordinates.add(vec2(0,d.y))))).add(snowPhysicalDepth(image.sample(coordinates.sub(vec2(0,d.y))))).mul(.125));
}
export function snowDeformedHeight(base,cut){return min(SNOW_MAX_METRES,max(0,min(base,SNOW_MAX_METRES).sub(cut.r.mul(SNOW_MAX_METRES))).add(min(base,cut.g.mul(SNOW_MAX_METRES)).mul(.16).mul(float(1).sub(cut.r))));}
export const leafSnowHeight=saved=>saved.rg.dot(vec2(65280,255)).div(65535).mul(SNOW_MAX_METRES);
export const inBounds=coordinates=>coordinates.greaterThanEqual(vec2(0)).all().and(coordinates.lessThanEqual(vec2(1)).all());
