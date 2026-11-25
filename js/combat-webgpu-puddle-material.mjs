import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,vec2,vec3,vec4,float,attribute,positionLocal,uv,cameraProjectionMatrix,viewportSize,varyingProperty,clamp,length,smoothstep,pow} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,finishMaterial} from './combat-webgpu-nodes.mjs';

export function createPuddleParticleMaterial(parameters){
 const {uniforms,vertexShader,fragmentShader,...flags}=parameters,material=new THREE.NodeMaterial();material.setValues(flags);material.name='Combat splash and mist (WebGPU)';
 const U=(name,type='float')=>live(uniforms,name,type),opacity=varyingProperty('float','puddleOpacity'),mist=varyingProperty('float','puddleMist');
 material.vertexNode=Fn(()=>{
  const position=attribute('particlePosition','vec3'),zoom=U('zoom'),anchor=U('anchor','vec2');
  const p=U('view','mat3').mul(vec3(position.xy,1)).xy.sub(vec2(0,position.z.mul(10))).toVar();p.assign(anchor.add(p.sub(anchor).mul(zoom)));
  opacity.assign(attribute('particleOpacity','float'));mist.assign(attribute('particleMist','float'));
  const size=clamp(attribute('particlePointSize','float').mul(zoom),mist.greaterThan(.5).select(2,1),mist.greaterThan(.5).select(70,7)).mul(U('pixelDensity'));
  const clip=cameraProjectionMatrix.mul(vec4(p,0,1)).toVar();clip.xy.addAssign(positionLocal.xy.mul(size).div(viewportSize).mul(2).mul(clip.w));return clip;
 })();
 material.fragmentNode=Fn(()=>{const d=length(uv().sub(.5)).mul(2);d.greaterThan(1).discard();return vec4(.72,.83,.86,opacity.mul(mist.greaterThan(.5).select(pow(float(1).sub(smoothstep(0,1,d)),2),float(1).sub(smoothstep(.4,1,d)))));})();
 return finishMaterial(material,uniforms);
}
