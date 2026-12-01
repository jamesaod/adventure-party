import {combatDisplayColor} from './combat-webgpu-color.mjs';
import * as TSL from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,liveImage,snowSampleDepth,snowDeformedHeight,inBounds} from './combat-webgpu-nodes.mjs';
const {Fn,If,Loop,vec2,vec3,vec4,float,property,reference,materialColor,materialRoughness,materialMetalness,diffuseColor,positionViewDirection,positionLocal,uv,varyingProperty,smoothstep,pow,clamp,modelWorldMatrix,varying,max,min,mix,dot,cos,sin,exp}=TSL;

// Applies the existing direct-unit patches to Three's corresponding native PBR
// material. Animation, skeletons, textures and per-actor uniforms stay owned by
// combat-direct-units and bindUnitSnowOcclusion.
export function prepareNativeUnitMaterial(source,material){
 const u={unitSaturation:source.userData.saturation,apMaterial:source.userData.apMaterial,apLight:source.userData.apLight},U=(name,type='float')=>live(u,name,type),ap=U('apMaterial','vec4');
 material.colorNode=Fn(()=>{const c=vec4(materialColor).toVar();c.rgb.assign(mix(vec3(dot(c.rgb,vec3(.2126,.7152,.0722))),c.rgb,U('unitSaturation')));return c;})();
 if(source.isMeshStandardMaterial){material.roughnessNode=max(materialRoughness,ap.x);material.metalnessNode=min(materialMetalness,ap.y);}
 const setupDiffuse=material.setupDiffuseColor.bind(material),setupLightingModel=material.setupLightingModel.bind(material),setupOutput=material.setupOutput.bind(material);
 const cap=source.userData.combatCorpseCap,corpse=source.userData.combatCorpseBody;
 const data=source.userData.unitSnow,images=[],submerged=property('float','unitSubmergedDepth');let burial=null;
 if(data){
  const image=name=>{const value=liveImage(data,name);images.push(value);return value;},coats=image('coats'),tracks=image('tracks'),stream=image('waterStream'),basins=image('waterBasins'),S=(name,type='float')=>live(data,name,type);
  const world=modelWorldMatrix.mul(vec4(positionLocal,1)),point=varying(vec3(S('ground','mat4').mul(vec4(world.x,0,world.z,1)).xy,world.y),'unitSnowPoint');
  const height=uv=>snowDeformedHeight(snowSampleDepth(coats,uv),tracks.sample(uv).rg);
  burial=Fn(()=>{submerged.assign(0);const metres=S('metres'),bodyHeight=point.z.div(max(.00001,metres));
   If(S('waterField','bool'),()=>{const ground=point.xy.div(vec2(128/3,128/3*.568329)),bounds=S('waterBounds','vec4'),state=S('waterState','vec3'),channel=vec4(0).toVar();If(state.x.greaterThan(0),()=>{channel.assign(stream.sample(ground.sub(bounds.xy).div(bounds.zw)));});const depth=basins.sample(ground.div(128).add(.5)).g.mul(.1524).toVar(),water=max(0,state.y.sub(.1524).add(depth)).toVar();If(channel.r.greaterThan(.001),()=>{depth.assign(channel.r);water.assign(channel.g);});If(water.greaterThan(.0005),()=>{submerged.assign(max(0,water.sub(depth).sub(bodyHeight.sub(state.z))));});}).Else(()=>{If(S('water').greaterThan(0),()=>{submerged.assign(max(0,S('water').sub(bodyHeight)));});});
   If(S('enabled','bool'),()=>{const bounds=S('bounds','vec4'),uv=point.xy.sub(bounds.xy).div(bounds.zw);If(inBounds(uv),()=>{const snowHeight=height(uv);snowHeight.greaterThan(.0005).and(bodyHeight.lessThan(snowHeight)).discard();const ceiling=float(.4572*1.16);If(bodyHeight.lessThan(ceiling),()=>{Loop({start:1,end:9,type:'int'},({i})=>{const rayHeight=mix(max(0,bodyHeight),ceiling,float(i).div(8)),world=point.xy.add(S('rise','vec2').mul(rayHeight.sub(bodyHeight))),rayUv=world.sub(bounds.xy).div(bounds.zw);If(inBounds(rayUv),()=>{height(rayUv).greaterThan(rayHeight.add(.0005)).discard();});});});});});
  },'void');
 }
 let capMap=null;if(cap){capMap=liveImage(cap,'map');images.push(capMap);const metres=live({metres:source.userData.corpseSnowMetres},'metres','float'),lift=TSL.attribute('snowLift','float');material.positionNode=Fn(()=>{const p=positionLocal.toVar();p.y.addAssign(dot(smoothstep(vec4(.015),vec4(.34),capMap.sample(uv())),vec4(.0127)).mul(metres).mul(lift));return p;})();}
 material.setupDiffuseColor=function(builder){setupDiffuse(builder);if(source.userData.workshopModelAppearance){const tone=key=>reference('value','float',{get value(){return source.userData.workshopModelAppearance[key];}}),h=tone('hue').mul(Math.PI/180),contrast=tone('contrast'),brightness=tone('brightness'),c=cos(h),s=sin(h),rgb=diffuseColor.rgb.toVar();diffuseColor.rgb.assign(vec3(dot(rgb,vec3(float(.213).add(c.mul(.787)).sub(s.mul(.213)),float(.715).sub(c.mul(.715)).sub(s.mul(.715)),float(.072).sub(c.mul(.072)).add(s.mul(.928)))),dot(rgb,vec3(float(.213).sub(c.mul(.213)).add(s.mul(.143)),float(.715).add(c.mul(.285)).add(s.mul(.140)),float(.072).sub(c.mul(.072)).sub(s.mul(.283)))),dot(rgb,vec3(float(.213).sub(c.mul(.213)).sub(s.mul(.787)),float(.715).sub(c.mul(.715)).add(s.mul(.715)),float(.072).add(c.mul(.928)).add(s.mul(.072))))));diffuseColor.rgb.assign(max(vec3(0),diffuseColor.rgb.sub(.5).mul(contrast).add(.5)).mul(brightness));}
 if(corpse)diffuseColor.rgb.assign(mix(diffuseColor.rgb,vec3(1),clamp(live(corpse,'amount','float').div(4).sub(.25),0,.75)));
 if(cap){const coverage=dot(smoothstep(vec4(.015),vec4(.34),capMap.sample(uv())),vec4(.25));coverage.lessThanEqual(0).discard();diffuseColor.a.mulAssign(coverage);}burial?.();};
 const setupLighting=material.setupLighting.bind(material);material.setupLighting=function(builder){if(builder.camera.isOrthographicCamera)positionViewDirection.assign(vec3(0,0,1));if(cap)property('vec3','corpsePointRadiance').assign(vec3(0));return setupLighting(builder);};
 material.setupLightingModel=function(builder){const model=setupLightingModel(builder);if(!model)return model;const finish=model.finish.bind(model);model.finish=builder=>{finish(builder);const {reflectedLight:r,outgoingLight}=builder.context,original=r.directDiffuse.add(r.indirectDiffuse).toVar(),scaled=original.mul(U('apLight','vec2').x).toVar(),peak=max(scaled.r,max(scaled.g,scaled.b));If(peak.greaterThan(.6),()=>{scaled.mulAssign(mix(1,float(.6).add(float(.6).mul(peak.sub(.6)).div(peak)).div(peak),ap.w));});outgoingLight.addAssign(scaled.sub(original));if(source.userData.combatShieldSurface){const shield=reference('value','float',{get value(){return globalThis.adventurePartyShieldSpecularTest===false?0:1;}});outgoingLight.subAssign(r.directSpecular.add(r.indirectSpecular).mul(float(1).sub(mix(1,ap.z,shield))));}
 if(cap){const ambient=clamp(live({ground:source.userData.corpseSnowGroundDisplay},'ground','vec3').mul(U('apLight','vec2').x),0,1),local=pow(max(vec3(0),property('vec3','corpsePointRadiance').mul(U('apLight','vec2').y).mul(U('apLight','vec2').x)),vec3(1/2.2)),peak=max(local.r,max(local.g,local.b)),bounded=vec3(1).sub(ambient).mul(local).mul(float(.35).div(float(.35).add(peak)));outgoingLight.assign(clamp(ambient.add(mix(local,bounded,ap.w)),0,1));}
 };return model;};
 material.setupOutput=function(builder,output){if(data){const visibility=exp(submerged.mul(-1.8)),tint=float(1).sub(exp(submerged.mul(-1.4))),rgb=output.rgb.toVar();rgb.assign(mix(rgb,vec3(dot(rgb,vec3(.2126,.7152,.0722))),tint.mul(.4)));rgb.mulAssign(mix(vec3(1),vec3(.62,.82,.92),tint).mul(exp(submerged.mul(-.65))));if(corpse)rgb.assign(combatDisplayColor(rgb));output=vec4(rgb,output.a.mul(visibility));if(!source.transparent&&!source.premultipliedAlpha)output=vec4(output.rgb.mul(visibility),output.a);}else if(corpse)output=vec4(combatDisplayColor(output.rgb),output.a);return setupOutput(builder,output);};
 let disposed=false;const cleanup=()=>{if(disposed)return;disposed=true;source.removeEventListener('dispose',cleanup);for(const image of images)image.dispose();};source.addEventListener('dispose',cleanup);material.combatNativeCleanup=cleanup;
 return material;
}

export function installNativeUnitMaterials(renderer){
 const original=renderer.library.fromMaterial.bind(renderer.library),cache=new WeakMap(),records=new Set();
 renderer.library.fromMaterial=source=>{
  if(!source.isNodeMaterial&&source.userData.combatWeaponFlameMask){const material=original(source),blade=source.userData.combatWeaponFlameMask.blade;if(!material)throw Error('Unsupported weapon flame mask material');const amount=blade?varying(TSL.attribute('flameBlade','float'),'vFlameBlade'):float(0);material.setupOutput=(builder,output)=>{const mask=blade?TSL.step(0,amount).mul(TSL.step(amount,1.04)):float(0);return vec4(vec3(mask),mask);};return material;}
  if(source.isNodeMaterial||!source.userData.unitSnow||!source.userData.saturation)return original(source);
  const prior=cache.get(source);if(prior?.version===source.version)return prior.material;
  if(prior){prior.release();}
  const base=original(source);if(!base)throw Error('Unsupported native combat character material: '+source.type);
  const record={material:prepareNativeUnitMaterial(source,base),version:source.version};record.release=()=>{record.material.combatNativeCleanup();source.removeEventListener('dispose',record.release);records.delete(record);if(cache.get(source)===record)cache.delete(source);};source.addEventListener('dispose',record.release);cache.set(source,record);records.add(record);return record.material;
 };
 return ()=>{renderer.library.fromMaterial=original;for(const r of [...records])r.release();records.clear();};
}
