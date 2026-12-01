import {liveImage} from './combat-webgpu-nodes.mjs';
// Native equivalents of the existing raster-upload and selection-outline passes.
// Callers retain their original uniforms, geometry, painter order and scheduling.
import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,vec2,vec4,float,uv,positionLocal,reference,texture,max,cos,sin} from '../assets/vendor/three-webgpu/three.tsl.min.js';

function live(u,name,type){return reference('value',type,u[name]);}
function image(uniforms,name){const node=liveImage(uniforms,name);return {node,dispose:()=>node.dispose()};}
function finish(material,uniforms,images){
 material.uniforms=uniforms;
 material.addEventListener('dispose',()=>images.forEach(i=>i.dispose()));
 return material;
}
export function createRasterMaterial(uniforms){
 const artwork=image(uniforms,'artwork');
 const material=new THREE.NodeMaterial();material.setValues({transparent:true,depthTest:false,depthWrite:false,toneMapped:false});
 material.name='Combat raster upload (WebGPU)';
 material.vertexNode=vec4(positionLocal.xy,0,1);
 material.fragmentNode=artwork.node.sample(uv());
 return finish(material,uniforms,[artwork]);
}
export function createOutlineMaterial(uniforms){
 const shape=image(uniforms,'shape'),occlusion=image(uniforms,'occlusion');
 const rect=live(uniforms,'rect','vec4'),viewport=live(uniforms,'viewport','vec2');
 const texel=live(uniforms,'texel','vec2'),radius=live(uniforms,'radius','float');
 const alpha=live(uniforms,'alpha','vec2'),color=live(uniforms,'color','color');
 const material=new THREE.NodeMaterial();material.setValues({transparent:true,depthTest:false,depthWrite:false,toneMapped:false});
 material.name='Combat selection outline (WebGPU)';
 material.vertexNode=Fn(()=>{const p=rect.xy.add(vec2(uv().x,float(1).sub(uv().y)).mul(rect.zw));return vec4(p.x.div(viewport.x).mul(2).sub(1),float(1).sub(p.y.div(viewport.y).mul(2)),0,1);})();
 material.fragmentNode=Fn(()=>{
  const center=shape.node.sample(uv()).a,nearby=float(0).toVar();
  for(let i=0;i<12;i++){const angle=float(i*.5235987756);const delta=vec2(cos(angle),sin(angle)).mul(texel).mul(radius);nearby.assign(max(nearby,shape.node.sample(uv().add(delta)).a));}
  const opacity=max(0,nearby.sub(center)).mul(alpha.y).mul(occlusion.node.sample(uv()).a);
  opacity.lessThan(.001).discard();return vec4(color,opacity);
 })();
 return finish(material,uniforms,[shape,occlusion]);
}
