// Native equivalent of combat-ground-cover.mjs's vertex/fragment shaders.
// Placement, geometry, sorting, caches and simulation remain in that owner.
import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,If,Loop,Break,vec2,vec3,vec4,ivec2,int,float,attribute,uv,positionLocal,normalLocal,instanceIndex,cameraProjectionMatrix,varyingProperty,viewportCoordinate,sin,cos,min,max,abs,pow,clamp,smoothstep,mix,normalize,length,dot,fract,floor,fwidth} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {live,liveImage,liveVec4Array,finishMaterial,snowSampleDepth,snowDeformedHeight,leafSnowHeight,inBounds} from './combat-webgpu-nodes.mjs';
import {SCENE_STYLE} from './exploration-scene-style.mjs';

const elevationScale=SCENE_STYLE.tacticalWallPixels/SCENE_STYLE.wallMetres;
const hash=p=>fract(sin(dot(p,vec2(127.1,311.7))).mul(43758.5453));
const noise=Fn(([p])=>{const i=floor(p),f=fract(p).toVar();f.assign(f.mul(f).mul(float(3).sub(f.mul(2))));return mix(mix(hash(i),hash(i.add(vec2(1,0))),f.x),mix(hash(i.add(vec2(0,1))),hash(i.add(vec2(1))),f.x),f.y);});

export function createGroundCoverMaterial(uniforms){
 const U=(name,type='float')=>live(uniforms,name,type),images=[];
 const I=name=>{const image=liveImage(uniforms,name);images.push(image);return image;};
 const instances=I('instances'),sortDepth=I('coverSortDepth'),snow=I('snowAccumulation'),tracks=I('snowFootprints'),debris=I('debrisPressure'),landing=I('leafLandingSnow');
 const depthMask=I('coverDepthMask'),leaf=I('leafArtwork'),lightMultiply=I('lightMultiply'),lightBoost=I('lightBoost'),scorch=I('groundScorch');
 const kind=U('kind'),combatView=U('combatView','mat3'),anchor=U('anchor','vec2'),zoom=U('zoom'),snowBounds=U('snowBounds','vec4');
 const depthEnabled=U('coverDepthEnabled','bool'),edgeAA=U('edgeAntialiasing','bool'),canopy=U('canopyBlade','bool');
 const movers=liveVec4Array(uniforms,'movers',32);
 const V={};for(const [name,type] of Object.entries({depth:'float',leafReady:'float',bladeEdge:'vec2',world:'vec2',uv:'vec2',normal:'vec3',local:'vec3',height:'float',seed:'float',field:'float',part:'float',visibility:'float',burial:'float'}))V[name]=varyingProperty(type,`cover_${name}`);
 const material=new THREE.NodeMaterial();material.setValues({side:THREE.DoubleSide,transparent:true,depthTest:false,depthWrite:false,toneMapped:false});material.name='Combat ground cover (WebGPU)';
 material.vertexNode=Fn(()=>{
  const id=int(instanceIndex).add(int(U('instanceStart'))),slot=ivec2(id.mod(128).mul(2),id.div(128));
  const root=instances.load(slot).toVar(),style=instances.load(slot.add(ivec2(1,0))).toVar();
  const corpsePressed=kind.lessThan(.5).or(abs(kind.sub(3)).lessThan(.1)).and(style.y.lessThan(0)).toVar();
  If(corpsePressed,()=>style.y.assign(style.y.negate().sub(1)));
  const range=U('coverDepthRange','vec2');V.depth.assign(0);If(depthEnabled,()=>V.depth.assign(sortDepth.load(ivec2(id.mod(128),id.div(128))).r.add(combatView.element(2).y).sub(range.x).div(range.y)));
  const rootScreen=combatView.mul(vec3(root.xy,1)).xy.toVar();rootScreen.assign(anchor.add(rootScreen.sub(anchor).mul(zoom)));
  const viewSize=U('viewSize','vec2');const offscreen=rootScreen.x.lessThan(-35).or(rootScreen.x.greaterThan(viewSize.x.add(35))).or(rootScreen.y.lessThan(-15)).or(rootScreen.y.greaterThan(viewSize.y.add(40)));
  const output=vec4(2,2,2,1).toVar();
  // A shader branch retains the original early-out without doing wind/snow work.
  If(offscreen.not(),()=>{
   const angle=style.x.mul(6.283185),cs=cos(angle),sn=sin(angle),size=style.x.mul(.65).add(.70);
   const rotate=v=>vec2(cs.mul(v.x).add(sn.mul(v.y)),sn.negate().mul(v.x).add(cs.mul(v.y)));
   const press=float(0).toVar(),woodPress=float(0).toVar(),rootUv=root.xy.sub(snowBounds.xy).div(snowBounds.zw);
   If(canopy.and(U('snowPress','bool')).and(inBounds(rootUv)),()=>press.assign(smoothstep(.008,.16,snowSampleDepth(snow,rootUv))));
   If(kind.lessThan(.5).and(U('debrisStrength').greaterThan(0)),()=>{const p=vec2(root.x,root.y.div(.568329)).sub(U('debrisBounds','vec4').xy).div(U('debrisBounds','vec4').zw);If(inBounds(p),()=>{woodPress.assign(debris.sample(p).r.mul(U('debrisStrength')));press.assign(max(press,woodPress));});});
   const leafNormal=vec3(rotate(normalLocal.xz),normalLocal.y).xzy.toVar();
   const local=positionLocal.toVar(),tangent=attribute('bladeTangent','vec3').toVar();
   local.xz.assign(rotate(local.xz).mul(size));tangent.xz.assign(rotate(tangent.xz).mul(size));
   local.y.mulAssign(kind.lessThan(.5).select(mix(.55,1.25,style.y),size));tangent.y.mulAssign(mix(.55,1.25,style.y));
   const fullHeight=max(.02,tangent.y.mul(.5)).toVar();
   If(kind.lessThan(.5),()=>{
    const t=positionLocal.y.div(.72),time=U('time');
    const gust=sin(time.mul(.8).add(root.x.mul(.009)).add(root.y.mul(.007))).mul(.6).add(sin(time.mul(1.7).add(root.x.mul(.031)).sub(root.y.mul(.012))).mul(.25));
    const wind=vec2(.075,.035).mul(gust).mul(U('windStrength')).mul(float(1).sub(press));
    local.xz.addAssign(wind.mul(t.mul(t)));tangent.xz.addAssign(wind.mul(2).mul(t).mul(attribute('bladeTangent','vec3').y.div(.72)));
    Loop({start:0,end:32,type:'int'},({i})=>{If(i.greaterThanEqual(U('moverCount','int')),()=>{Break();});const mover=movers.element(i),d=root.xy.sub(mover.xy).div(vec2(root.z,root.z.mul(root.w)));
     If(mover.z.greaterThan(.08).and(abs(d).greaterThan(vec2(mover.z)).any()).not(),()=>{const distance=length(d),push=float(1).sub(smoothstep(.08,mover.z,distance)),force=d.div(max(.05,distance)).mul(push).mul(.24);local.xz.addAssign(force.mul(t));local.y.mulAssign(float(1).sub(push.mul(mover.w)));tangent.xz.addAssign(force.mul(attribute('bladeTangent','vec3').y.div(.72)));tangent.y.mulAssign(float(1).sub(push.mul(mover.w)));});
    });
   });
   If(corpsePressed,()=>press.assign(1));
   If(press.greaterThan(0),()=>{const lay=vec2(cos(angle.add(1.7)),sin(angle.add(1.7))),scaleY=mix(1,min(1,float(.006).div(fullHeight)),press).mul(float(1).sub(woodPress));const tip=clamp(uv().y,0,1),slope=press.mul(tip.mul(.50).add(.35)),lift=local.y.toVar();local.xz.addAssign(lay.mul(lift).mul(press).mul(tip.mul(.25).add(.35)));local.y.mulAssign(scaleY);tangent.xz.addAssign(lay.mul(tangent.y).mul(slope));tangent.y.mulAssign(scaleY);leafNormal.assign(normalize(vec3(leafNormal.x,leafNormal.y.sub(dot(lay.mul(slope),leafNormal.xz)).div(max(.001,scaleY)),leafNormal.z)));});
   local.mulAssign(kind.lessThan(1.5).select(.5,1));
   const world=root.xy.add(local.xz.mul(vec2(root.z,root.z.mul(root.w)))).toVar(),height=max(0,local.y).toVar(),suv=world.sub(snowBounds.xy).div(snowBounds.zw),burial=float(0).toVar();
   If(inBounds(suv),()=>burial.assign(snowDeformedHeight(snowSampleDepth(snow,suv),tracks.sample(suv).rg)));
   V.leafReady.assign(1);If(kind.greaterThan(3.5).and(style.y.greaterThan(0)),()=>{const leafId=int(style.y).sub(1),saved=landing.load(ivec2(leafId.mod(256),leafId.div(256)));V.leafReady.assign(saved.b);height.addAssign(min(leafSnowHeight(saved),burial));});
   const screen=combatView.mul(vec3(world,1)).xy.sub(vec2(0,height.add(style.w).mul(elevationScale))).toVar();screen.assign(anchor.add(screen.sub(anchor).mul(zoom)));output.assign(cameraProjectionMatrix.mul(vec4(screen,0,1)));
   V.world.assign(world);V.height.assign(height);V.burial.assign(burial);V.seed.assign(style.x);V.field.assign(style.y);V.visibility.assign(style.z);V.uv.assign(uv());V.local.assign(local);V.part.assign(attribute('part','float'));V.normal.assign(leafNormal);V.bladeEdge.assign(vec2(0));
   If(kind.lessThan(.5).and(edgeAA),()=>{
    const bladeAcross=attribute('bladeAcross','vec2'),across=rotate(bladeAcross).mul(size).mul(.5).mul(vec2(root.z,root.z.mul(root.w)));
    const along=combatView.mul(vec3(tangent.xz.mul(.5).mul(vec2(root.z,root.z.mul(root.w))),0)).xy.sub(vec2(0,tangent.y.mul(.5*elevationScale))),viewport=U('coverViewport','vec2');
    const acrossPixels=cameraProjectionMatrix.mul(vec4(combatView.mul(vec3(across,0)).xy.mul(zoom),0,0)).xy.mul(viewport).mul(.5),alongPixels=cameraProjectionMatrix.mul(vec4(along.mul(zoom),0,0)).xy.mul(viewport).mul(.5);
    const edgeNormal=vec2(alongPixels.y.negate(),alongPixels.x).div(max(.00001,length(alongPixels))).toVar(),halfWidth=dot(acrossPixels,edgeNormal).toVar();edgeNormal.mulAssign(halfWidth.lessThan(0).select(-1,1));halfWidth.assign(abs(halfWidth));
    const side=length(bladeAcross).lessThan(.000001).select(0,uv().x.mul(2).sub(1));output.xy.addAssign(edgeNormal.mul(side).div(viewport).mul(output.w));V.bladeEdge.assign(vec2(side.mul(halfWidth.add(.5)),halfWidth));
   });
  });
  return output;
 })();
 material.fragmentNode=Fn(()=>{
  If(depthEnabled.and(kind.lessThan(3.5)),()=>{const size=U('coverDepthSize','vec2');const coords=vec2(viewportCoordinate.x,size.y.sub(viewportCoordinate.y)).div(size);const mask=depthMask.sample(coords),depth=dot(mask.rgb,vec3(65536,256,1)).mul(255/16777215);mask.a.greaterThan(.5).and(V.depth.lessThanEqual(depth.add(.5/16777215))).discard();});
  const snowEdge=max(.002,fwidth(V.height.sub(V.burial))),alpha=smoothstep(snowEdge.negate(),snowEdge,V.height.sub(V.burial).sub(.002)).toVar();alpha.lessThan(.01).discard();
  const color=vec3(0).toVar(),shade=float(1).toVar(),daylight=U('daylight');
  If(kind.greaterThan(3.5),()=>{const texel=leaf.sample(V.uv);alpha.mulAssign(smoothstep(.20,.65,texel.a));alpha.lessThan(.01).or(V.leafReady.lessThan(.5)).discard();color.assign(texel.rgb.mul(mix(vec3(.62,.70,.48),vec3(.62,.48,.36),U('leafAutumn'))).mul(mix(.78,1,V.seed)));shade.assign(daylight.mul(.22).add(.78));
  }).ElseIf(kind.lessThan(.5),()=>{
   If(edgeAA,()=>{alpha.mulAssign(clamp(V.bladeEdge.y.add(.5).sub(abs(V.bladeEdge.x)),0,min(1,V.bladeEdge.y.mul(2))));}).Else(()=>{const edge=min(V.uv.x,float(1).sub(V.uv.x)),aa=max(.025,fwidth(V.uv.x).mul(.72));alpha.mulAssign(smoothstep(0,aa,edge));});
   const green=mix(vec3(.20,.28,.085),vec3(.36,.43,.14),V.seed).toVar();color.assign(mix(green,vec3(.49,.43,.24),smoothstep(.48,.76,V.seed).mul(float(1).sub(V.field)).mul(U('dryAmount'))));
   If(canopy,()=>{green.assign(mix(vec3(.27,.36,.10),vec3(.40,.50,.16),clamp(V.field,0,1)));color.assign(mix(green,vec3(.48,.42,.21),smoothstep(.60,.90,V.seed).mul(U('dryAmount')).mul(.4)));color.mulAssign(mix(.58,1.06,smoothstep(0,.9,V.uv.y)));});
   color.mulAssign(U('grassTint','vec3'));color.mulAssign(mix(.78,1.12,smoothstep(0,.85,V.uv.y)));const ridge=float(1).sub(smoothstep(.025,.23,abs(V.uv.x.sub(.5))));color.mulAssign(ridge.mul(.08).add(.96));color.addAssign(vec3(.018,.020,.006).mul(smoothstep(.72,1,V.uv.y)));
   const facing=dot(normalize(V.normal),normalize(U('sunDirection','vec3'))),diffuse=abs(facing),transmission=pow(max(0,facing.negate()),2);shade.assign(float(.88).add(daylight.mul(float(.10).add(diffuse.mul(.16)).add(transmission.mul(.14)))).mul(U('grassBrightness')).mul(float(1).sub(clamp(daylight,0,1).mul(.10))));
  }).ElseIf(kind.lessThan(1.5),()=>{const grain=noise(V.local.xz.mul(90)),mottle=noise(V.local.xz.mul(23).add(V.seed.mul(9)));color.assign(mix(vec3(.26,.255,.22),vec3(.48,.465,.40),mottle).mul(grain.mul(.2).add(.9)));const moss=smoothstep(.56,.76,noise(V.local.xz.mul(15).add(V.seed.mul(17)))).mul(smoothstep(.02,.10,V.height));color.assign(mix(color,vec3(.23,.28,.12),moss.mul(.65)));shade.assign(float(.65).add(daylight.mul(.45).mul(max(0,dot(normalize(V.normal),U('sunDirection','vec3'))))));
  }).Else(()=>{const grain=noise(vec2(V.uv.x.mul(45),V.uv.y.mul(7)).add(V.seed.mul(8)));color.assign(mix(vec3(.16,.115,.065),vec3(.38,.29,.16),grain));If(V.part.greaterThan(3.5),()=>color.assign(vec3(.47,.36,.21)));shade.assign(float(.7).add(daylight.mul(.35).mul(max(0,dot(normalize(V.normal),U('sunDirection','vec3'))))));});
  const light=vec3(1).toVar();If(U('useLightMap','bool'),()=>{const bounds=U('lightBounds','vec4'),p=V.world.sub(bounds.xy).div(bounds.zw).toVar();p.y.assign(float(1).sub(p.y));light.assign(lightMultiply.sample(p).rgb.div(max(vec3(.001),vec3(1).sub(lightBoost.sample(p).rgb))));});
  If(U('useScorch','bool'),()=>{const bounds=U('scorchBounds','vec4'),p=V.world.sub(bounds.xy).div(bounds.zw).toVar();p.y.assign(float(1).sub(p.y));color.assign(mix(color,vec3(.065,.055,.035),scorch.sample(clamp(p,0,1)).a.mul(.9)));});
  return vec4(clamp(color.mul(shade).mul(light).mul(V.visibility),0,1),alpha);
 })();
 return finishMaterial(material,uniforms,images);
}
