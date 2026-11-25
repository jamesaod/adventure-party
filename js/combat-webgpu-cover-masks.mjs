import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,If,vec2,vec4,ivec2,int,float,attribute,positionLocal,varyingProperty,min,clamp,floor} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,liveImage,finishMaterial,inBounds,snowSampleDepth,snowDeformedHeight,leafSnowHeight} from './combat-webgpu-nodes.mjs';
import {SNOW_MAX_METRES} from './combat-snow-depth.mjs';

export function createLeafLandingMaterial(uniforms){
 const U=(name,type='float')=>live(uniforms,name,type),snow=liveImage(uniforms,'snowAccumulation'),tracks=liveImage(uniforms,'snowFootprints'),previous=liveImage(uniforms,'previous');
 const result=varyingProperty('vec4','leafLandingResult');
 const material=new THREE.NodeMaterial();material.setValues({depthTest:false,depthWrite:false,toneMapped:false});material.name='Combat leaf snow landing (WebGPU)';
 material.vertexNode=Fn(()=>{
  const landing=attribute('landing','vec2'),id=int(landing.x),cell=ivec2(id.mod(256),id.div(256));
  result.assign(vec4(0));
  If(U('now').greaterThanEqual(landing.y),()=>{
   const bounds=U('snowBounds','vec4'),p=positionLocal.xy.sub(bounds.xy).div(bounds.zw),height=float(0).toVar();
   If(inBounds(p),()=>{height.assign(snowDeformedHeight(snowSampleDepth(snow,p),tracks.sample(p).rg));});
   const old=previous.load(cell);If(old.b.greaterThan(.5),()=>{height.assign(min(height,leafSnowHeight(old)));});
   const q=floor(clamp(height.div(SNOW_MAX_METRES),0,1).mul(65535).add(.5));result.assign(vec4(floor(q.div(256)).div(255),q.mod(256).div(255),1,1));
  });
  return vec4(vec2(cell).add(.5).div(vec2(256,U('rows'))).mul(2).sub(1),0,1);
 })();
 material.fragmentNode=result;
 return finishMaterial(material,uniforms,[snow,tracks,previous]);
}

export function createCoverDepthMaterial(original,actorDepth){
 if(!original.isNodeMaterial||!original.fragmentNode)throw Error('Cover depth requires the original material to be ported to WebGPU first.');
 const material=original.clone();material.name='Combat painter-depth mask (WebGPU)';
 material.setValues({transparent:false,depthTest:false,depthWrite:false,blending:THREE.NoBlending,toneMapped:false,premultipliedAlpha:false});
 const depth=live({actorDepth},'actorDepth','float');
 material.fragmentNode=Fn(()=>{const color=original.fragmentNode; color.a.lessThan(.05).discard();const n=floor(clamp(depth,0,1).mul(16777215).add(.5));return vec4(floor(n.div(65536)),floor(n.div(256)).mod(256),n.mod(256),255).div(255);})();
 return material;
}
