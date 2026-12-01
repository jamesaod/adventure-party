// Existing combat model/tree image resolve: preserve coverage, outlines and color.
import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,If,vec2,vec3,vec4,float,uv,reference,max,mix,pow,acesFilmicToneMapping} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,liveImage,finishMaterial} from './combat-webgpu-nodes.mjs';
export function createModelResolveMaterial(uniforms,renderer){
 const U=(name,type='float')=>live(uniforms,name,type),artwork=liveImage(uniforms,'artwork'),wood=liveImage(uniforms,'woodMask');
 const material=new THREE.NodeMaterial();material.setValues({transparent:true,depthTest:false,depthWrite:false,toneMapped:false,blending:THREE.CustomBlending,blendSrc:THREE.OneFactor,blendDst:THREE.OneMinusSrcAlphaFactor,blendSrcAlpha:THREE.OneFactor,blendDstAlpha:THREE.OneMinusSrcAlphaFactor});material.name='Combat model image resolve (WebGPU)';
 const rect=U('rect','vec4'),viewport=U('viewport','vec2'),step=U('outlineStep','vec2');
 const mapping=reference('value','int',{get value(){const target=renderer.getRenderTarget();return target&&!target.isXRRenderTarget?THREE.NoToneMapping:renderer.toneMapping;}}),exposure=reference('toneMappingExposure','float',renderer);
 const srgb=reference('value','bool',{get value(){const target=renderer.getRenderTarget();return (target?target.texture.colorSpace:renderer.outputColorSpace)===THREE.SRGBColorSpace;}});
 material.vertexNode=Fn(()=>{const p=rect.xy.add(vec2(uv().x,float(1).sub(uv().y)).mul(rect.zw));return vec4(p.x.div(viewport.x).mul(2).sub(1),float(1).sub(p.y.div(viewport.y).mul(2)),0,1);})();
 material.fragmentNode=Fn(()=>{
  const t=artwork.sample(uv()).toVar(),edge=float(0).toVar(),woodEdge=float(0).toVar();
  If(U('firOutline','bool'),()=>{const nearby=float(0).toVar();for(const [x,y] of [[1,0],[-1,0],[0,1],[0,-1],[.70710678,.70710678],[-.70710678,-.70710678],[.70710678,-.70710678],[-.70710678,.70710678]])nearby.assign(max(nearby,artwork.sample(uv().add(step.mul(vec2(x,y)))).a));edge.assign(max(0,nearby.sub(t.a)).mul(U('outlineOpacity')));});
  If(U('woodOutline','bool'),()=>{const center=wood.sample(uv()).r,nearby=center.toVar();for(let x=-1;x<=1;x++)for(let y=-1;y<=1;y++)nearby.assign(max(nearby,wood.sample(uv().add(step.mul(vec2(x,y)).mul(x!==0&&y!==0?.70710678:1))).r));woodEdge.assign(max(0,nearby.sub(center)).mul(U('woodOpacity')));edge.mulAssign(float(1).sub(nearby));});
  t.a.lessThanEqual(0).and(edge.lessThanEqual(0)).and(woodEdge.lessThanEqual(0)).discard();
  const color=t.rgb.div(max(t.a,.00001)).toVar(),alpha=t.a.toVar();
  If(U('displaySpace','bool').not(),()=>{If(mapping.equal(THREE.ACESFilmicToneMapping),()=>{color.assign(acesFilmicToneMapping(color,exposure));});If(srgb,()=>{color.assign(color.lessThanEqual(vec3(.0031308)).select(color.mul(12.92),pow(color,vec3(1/2.4)).mul(1.055).sub(.055)));});});
  color.mulAssign(alpha);color.addAssign(mix(U('outlineColor','vec3'),vec3(.40,.52,.65),U('snowOutline')).mul(edge).mul(float(1).sub(t.a)));alpha.addAssign(edge.mul(float(1).sub(t.a)));color.mulAssign(float(1).sub(woodEdge));alpha.addAssign(woodEdge.mul(float(1).sub(alpha)));return vec4(color,alpha);
 })();
 return finishMaterial(material,uniforms,[artwork,wood]);
}
