import * as THREE from '../assets/vendor/three-webgpu/three.webgpu.min.js';
import {Fn,If,vec2,vec3,vec4,float,reference,texture,varying,positionLocal,modelWorldMatrix,normalWorldGeometry,positionWorld,mix,clamp} from '../assets/vendor/three-webgpu/three.tsl.min.js';
import {treeMotion} from './combat-webgpu-tree-material.mjs';

// Keep the tree owner's LightShadow instances and invalidation rules. Native
// Three otherwise captures the first light.shadow and ignores later cache swaps.
export function installNativeTreeShadows(renderer){
 const lights=new Map(),depthMaterials=new Map();let updates=0;
 function depthMaterial(mesh,source){
  const custom=mesh.customDepthMaterial,key=(custom||source).uuid+':'+source.side+':'+source.shadowSide;let record=depthMaterials.get(key);if(record){record.visible=source.visible;return record;}
  const material=new THREE.MeshBasicNodeMaterial({color:0xffffff,toneMapped:false,side:source.shadowSide??({[THREE.FrontSide]:THREE.BackSide,[THREE.BackSide]:THREE.FrontSide,[THREE.DoubleSide]:THREE.DoubleSide}[source.side]),depthTest:true,depthWrite:true});
  material.visible=source.visible;
  const data=(custom||source).userData;
  if(data.combatTreeMotion)material.positionNode=treeMotion(data.combatTreeMotion).deform(positionLocal);
  // Filled foliage depth intentionally ignores needle alpha, as the existing
  // custom depth shader does. Ordinary casters retain their source cutout.
  if(!custom){material.map=source.map;material.alphaMap=source.alphaMap;material.alphaTest=source.alphaToCoverage ? .5 : source.alphaTest;}
  if(data.oakGroundClipInstalled){const worldHeight=varying(modelWorldMatrix.mul(vec4(positionLocal,1)).y);const diffuse=material.setupDiffuseColor.bind(material);material.setupDiffuseColor=builder=>{diffuse(builder);worldHeight.lessThan(0).discard();};}
  const owners=[...new Set([source,custom].filter(Boolean))];
  const release=()=>{depthMaterials.delete(key);material.dispose();};
  for(const owner of owners)owner.addEventListener('dispose',release);
  material.addEventListener('dispose',()=>{for(const owner of owners)owner.removeEventListener('dispose',release);});
  depthMaterials.set(key,material);return material;
 }
 function shadowNode(light){
  if(lights.has(light))return lights.get(light);
  const current=(name,type)=>reference('value',type,{get value(){return light.shadow[name];}}),map=()=>light.shadow.map.depthTexture;
  const depthSource=texture(map()).onRenderUpdate(()=>map());
  const node=Fn(()=>{const projected=varying(current('matrix','mat4').mul(modelWorldMatrix.mul(vec4(positionLocal,1)).add(vec4(normalWorldGeometry.mul(current('normalBias','float')),0)))),q=projected.xyz.div(projected.w),coord=vec3(q.x,float(1).sub(q.y),q.z.mul(2).sub(1).add(current('bias','float'))),sum=float(0).toVar(),size=current('mapSize','vec2'),radius=current('radius','float');
   If(coord.x.greaterThanEqual(0).and(coord.x.lessThanEqual(1)).and(coord.y.greaterThanEqual(0)).and(coord.y.lessThanEqual(1)).and(coord.z.lessThanEqual(1)),()=>{for(const [x,y]of [[-1,-1],[0,-1],[1,-1],[-.5,-.5],[0,-.5],[.5,-.5],[-1,0],[-.5,0],[0,0],[.5,0],[1,0],[-.5,.5],[0,.5],[.5,.5],[-1,1],[0,1],[1,1]]){const point=clamp(coord.xy.add(vec2(x,y).mul(radius).div(size)),vec2(.5).div(size),vec2(1).sub(vec2(.5).div(size))),depth=depthSource.sample(point).compare(coord.z);sum.addAssign(depth);}}).Else(()=>{sum.assign(17);});return mix(1,sum.div(17),current('intensity','float'));
  })();lights.set(light,node);return node;
 }
 function prepare(scene,camera,light){
  if(!light.castShadow||!renderer.shadowMap.enabled)return;
  const shadow=light.shadow;
  if(!shadow.map){const depth=new THREE.DepthTexture(shadow.mapSize.x,shadow.mapSize.y,THREE.FloatType);depth.compareFunction=THREE.LessEqualCompare;depth.minFilter=depth.magFilter=THREE.NearestFilter;shadow.map=new THREE.RenderTarget(shadow.mapSize.x,shadow.mapSize.y,{depthTexture:depth});shadow.needsUpdate=true;}
  shadow.shadowNode=shadowNode(light);
  // An unchanged receiver still depends on the currently selected cached map.
  // Explicitly expose that node dependency to the native material observer.
  scene.traverse(o=>{if(o.isMesh&&o.receiveShadow)for(const m of [o.material].flat())m.receivedShadowPositionNode??=positionWorld;});
  if(!shadow.autoUpdate&&!shadow.needsUpdate)return;
  const target=renderer.getRenderTarget(),clear=renderer.getClearColor(new THREE.Color()),alpha=renderer.getClearAlpha(),enabled=renderer.shadowMap.enabled,override=scene.overrideMaterial,restore=[];
  scene.updateMatrixWorld(true);light.target.updateMatrixWorld(true);shadow.camera.coordinateSystem=renderer.coordinateSystem;shadow.camera.updateProjectionMatrix();shadow.updateMatrices(light);shadow.map.setSize(shadow.mapSize.x,shadow.mapSize.y);
  scene.traverse(o=>{if(!o.isMesh)return;restore.push([o,o.material,o.visible]);if(!o.castShadow)o.visible=false;else o.material=Array.isArray(o.material)?o.material.map(m=>depthMaterial(o,m)):depthMaterial(o,o.material);});
  try{renderer.shadowMap.enabled=false;scene.overrideMaterial=null;renderer.setRenderTarget(shadow.map);renderer.setClearColor(0,0);renderer.clear(true,true,false);renderer.render(scene,shadow.camera);shadow.needsUpdate=false;updates++;}
  finally{for(const [o,m,v]of restore){o.material=m;o.visible=v;}scene.overrideMaterial=override;renderer.shadowMap.enabled=enabled;renderer.setRenderTarget(target);renderer.setClearColor(clear,alpha);}
 }
 renderer.combatPrepareTreeShadows=prepare;
 return {diagnostics:()=>({updates,materials:depthMaterials.size}),dispose(){delete renderer.combatPrepareTreeShadows;for(const material of depthMaterials.values())material.dispose();depthMaterials.clear();lights.clear();}};
}
