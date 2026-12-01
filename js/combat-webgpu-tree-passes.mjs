import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,vec2,vec4,float,uv,positionLocal,modelWorldMatrix,cameraProjectionMatrix,cameraViewMatrix,max} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,liveImage,finishMaterial} from './combat-webgpu-nodes.mjs';
export function createNativeTreePassMaterial(source,motionFactory){
 const u=source.uniforms,material=new THREE.NodeMaterial();
 material.setValues({side:source.side,depthTest:source.depthTest,depthWrite:source.depthWrite,transparent:source.transparent,blending:source.blending,toneMapped:source.toneMapped});
 if(source.userData.combatTreePass==='blur'){
  const image=liveImage(u,'source'),step=live(u,'step','vec2');material.vertexNode=vec4(positionLocal.xy,0,1);
  material.fragmentNode=Fn(()=>{const p=uv(),alpha=image.sample(p).a.mul(.25).toVar();for(const offset of [vec2(step.x,0),vec2(step.x.negate(),0),vec2(0,step.y),vec2(0,step.y.negate())])alpha.addAssign(image.sample(p.add(offset)).a.mul(.125));for(const offset of [step,step.negate(),vec2(step.x,step.y.negate()),vec2(step.x.negate(),step.y)])alpha.addAssign(image.sample(p.add(offset)).a.mul(.0625));return vec4(0,0,0,alpha);})();return finishMaterial(material,u,[image]);
 }
 if(source.userData.combatTreePass!=='shadow')throw Error('Unknown native tree pass');
 const motion=motionFactory(u),direction=live(u,'sunDirection','vec3');
 material.vertexNode=Fn(()=>{const p=modelWorldMatrix.mul(vec4(motion.deform(positionLocal),1)).toVar();p.xz.subAssign(max(0,p.y).mul(direction.xz).div(max(.08,direction.y)));p.y.assign(0);return cameraProjectionMatrix.mul(cameraViewMatrix.mul(p));})();material.fragmentNode=vec4(0,0,0,1);return finishMaterial(material,u);
}
