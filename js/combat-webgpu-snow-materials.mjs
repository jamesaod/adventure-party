import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,If,vec2,vec3,vec4,float,attribute,uv,positionLocal,viewportSize,viewportCoordinate,varyingProperty,length,abs,min,max,sin,cos,mix,step,smoothstep,clamp} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,liveImage,finishMaterial,inBounds} from './combat-webgpu-nodes.mjs';

function setup(parameters,name){const {uniforms,vertexShader,fragmentShader,...flags}=parameters;const material=new THREE.NodeMaterial();material.setValues(flags);material.name=name+' (WebGPU)';return {uniforms,material,U:(key,type='float')=>live(uniforms,key,type)};}
const boundsPosition=bounds=>vec4(positionLocal.xy.sub(bounds.xy).div(bounds.zw).mul(2).sub(1),0,1);
export function createSnowCopyMaterial(parameters){const {uniforms,material}=setup(parameters,'Combat snow field copy'),image=liveImage(uniforms,uniforms.mask?'mask':'map');material.vertexNode=vec4(positionLocal.xy,0,1);material.fragmentNode=image.sample(uv());return finishMaterial(material,uniforms,[image]);}
export function createSnowMeltMaterial(parameters){const {uniforms,material,U}=setup(parameters,'Combat snow melt');material.vertexNode=boundsPosition(U('bounds','vec4'));material.fragmentNode=vec4(U('coatColor','vec3'),U('amount'));return finishMaterial(material,uniforms);}
export function createSnowCorpseCutMaterial(parameters){const {uniforms,material,U}=setup(parameters,'Combat snow body cut');material.vertexNode=boundsPosition(U('bounds','vec4'));material.fragmentNode=vec4(1,0,0,1);return finishMaterial(material,uniforms);}
export function createSnowFootprintMaterial(parameters){
 const {uniforms,material,U}=setup(parameters,'Combat snow footprint'),amount=varyingProperty('float','footAmount'),ratio=varyingProperty('float','footRatio');
 material.vertexNode=Fn(()=>{amount.assign(attribute('strength','float'));ratio.assign(attribute('aspect','float'));return boundsPosition(U('bounds','vec4'));})();
 material.fragmentNode=Fn(()=>{const r=length(vec2(max(abs(uv().x).mul(ratio).sub(ratio.sub(1)),0),uv().y)),cut=float(1).sub(smoothstep(.65,1,r)).mul(amount);return vec4(cut,0,0,cut);})();return finishMaterial(material,uniforms);
}
export function createSnowBankMaterial(parameters){
 const {uniforms,material,U}=setup(parameters,'Combat footprint rim'),cuts=liveImage(uniforms,'cuts');material.vertexNode=vec4(positionLocal.xy,0,1);
 material.fragmentNode=Fn(()=>{const cut=p=>cuts.sample(clamp(p,0,1)).r,center=cut(uv()),edge=float(0).toVar();for(let i=0;i<8;i++){const angle=float(i*.785398163),d=vec2(cos(angle),sin(angle)).mul(U('reach','vec2'));edge.assign(max(edge,max(cut(uv().add(d)).mul(.55),cut(uv().add(d.mul(.5))))));}const bank=max(0,edge.sub(center)).mul(float(1).sub(center));return vec4(center,bank,0,max(center,bank));})();return finishMaterial(material,uniforms,[cuts]);
}
export function createSnowDepositMaterial(parameters){
 const {uniforms,material,U}=setup(parameters,'Combat snow grain deposit'),allowed=liveImage(uniforms,'groundAllowed'),brushes=liveImage(uniforms,'brushes'),shelter=liveImage(uniforms,'snowShelter'),coat=varyingProperty('vec2','snowDepositCoat');
 material.vertexNode=Fn(()=>{const position=attribute('particlePosition','vec3'),bounds=U('bounds','vec4');coat.assign(attribute('particleCoat','vec2'));const center=position.xy.sub(bounds.xy).div(bounds.zw).mul(2).sub(1);return vec4(center.add(positionLocal.xy.mul(position.z).div(viewportSize).mul(2)),0,1);})();
 material.fragmentNode=Fn(()=>{
  const dimensions=vec2(allowed.size()),pixel=vec2(viewportCoordinate.x,dimensions.y.sub(viewportCoordinate.y)),bounds=U('bounds','vec4');allowed.load(pixel).r.lessThan(.001).discard();coat.y.lessThan(0).discard();
  const world=bounds.xy.add(pixel.div(dimensions).mul(bounds.zw)),shelterBounds=U('snowShelterBounds','vec4'),suv=world.sub(shelterBounds.xy).div(shelterBounds.zw);If(inBounds(suv),()=>{shelter.sample(suv).r.lessThanEqual(0).discard();});
  // Plane UV.y already equals 1 - the original gl_PointCoord.y.
  const dose=brushes.sample(vec2(coat.x.add(uv().x).div(16),uv().y)).r;dose.lessThanEqual(0).discard();const layer=vec3(float(1).sub(step(.5,coat.y)),step(.5,coat.y).mul(float(1).sub(step(1.5,coat.y))),step(1.5,coat.y));return vec4(layer.mul(dose),0);
 })();return finishMaterial(material,uniforms,[allowed,brushes,shelter]);
}
export function createSnowFlakeMaterial(parameters){
 const {uniforms,material,U}=setup(parameters,'Combat snowflake and steam'),puff=varyingProperty('float','snowPuff');
 material.vertexNode=Fn(()=>{const position=attribute('particlePosition','vec3'),zoom=U('zoom'),anchor=U('anchor','vec2'),size=U('size','vec2'),p=U('view','mat3').mul(vec3(position.xy,1)).xy.sub(vec2(0,position.z)).toVar();p.assign(anchor.add(p.sub(anchor).mul(zoom)));puff.assign(attribute('particleSteamStage','float'));const pointSize=puff.greaterThan(0).select(clamp(puff.mul(12).add(5).mul(zoom),3,24),clamp(zoom.mul(2.5),1.5,4));return vec4(vec2(p.x.div(size.x).mul(2).sub(1),float(1).sub(p.y.div(size.y).mul(2))).add(positionLocal.xy.mul(pointSize).div(viewportSize).mul(2)),0,1);})();
 material.fragmentNode=Fn(()=>{const a=float(1).sub(smoothstep(puff.greaterThan(0).select(0,.15),.5,length(uv().sub(.5))));return vec4(puff.greaterThan(0).select(vec3(1),vec3(.85,.9,1)),a.mul(puff.greaterThan(0).select(float(1).sub(puff).mul(.75),.8)));})();return finishMaterial(material,uniforms);
}

// WebGPU only has one-pixel point primitives. Expand the original particle
// buffers as instanced quads; keep the existing arrays, draw ranges and updates.
export function createCombatPointQuads(source,material){
 const plane=new THREE.PlaneGeometry(1,1),geometry=new THREE.InstancedBufferGeometry();geometry.index=plane.index;for(const [name,value] of Object.entries(plane.attributes))geometry.setAttribute(name,value);
 const mesh=new THREE.Mesh(geometry,material);mesh.frustumCulled=false;const versions=new Map();
 function sync(){for(const [name,sourceAttribute] of Object.entries(source.attributes)){const targetName='particle'+name[0].toUpperCase()+name.slice(1);let target=geometry.getAttribute(targetName);if(!target||target.array!==sourceAttribute.array){target=new THREE.InstancedBufferAttribute(sourceAttribute.array,sourceAttribute.itemSize,sourceAttribute.normalized).setUsage(sourceAttribute.usage);geometry.setAttribute(targetName,target);versions.delete(name);}if(versions.get(name)!==sourceAttribute.version){target.clearUpdateRanges();for(const range of sourceAttribute.updateRanges)target.addUpdateRange(range.start,range.count);target.needsUpdate=true;versions.set(name,sourceAttribute.version);}}
  if(source.drawRange.start!==0)throw Error('Combat particle buffers require a zero-based draw range.');geometry.instanceCount=Math.min(source.drawRange.count,source.getAttribute('position')?.count||0);
 }
 mesh.onBeforeRender=sync;sync();source.addEventListener('dispose',()=>geometry.dispose());return mesh;
}
