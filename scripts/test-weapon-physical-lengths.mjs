import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {registerHooks} from 'node:module';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createWeaponAttachment,studioWeapon} from '../js/studio-equipment.mjs';
registerHooks({resolve(s,c,n){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:n(s,c)}});
const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
for(const [id,inches] of [['longsword-1',45],['shortsword-1',30],['axe-1',28],['spear-1',78],['longbow-1',72],['voulge-guisarme-1',84]]){
 const preset=studioWeapon(id),b=readFileSync(preset.file);
 const g=await new GLTFLoader().register(()=>({name:'test-material',loadMaterial:()=>Promise.resolve(new T.MeshStandardMaterial())})).parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength),'');
 g.scene.updateMatrixWorld(true);const bounds=new T.Box3();g.scene.traverse(o=>{if(o.isMesh){const p=o.geometry.attributes.position;for(let i=0;i<p.count;i++)bounds.expandByPoint(new T.Vector3().fromBufferAttribute(p,i).applyMatrix4(o.matrixWorld));}});const a=new T.Vector3(0,bounds.min.y,0),z=new T.Vector3(0,bounds.max.y,0);
 for(const sourceScale of [.01,1,100])for(const worldUnits of [1,64/3.048]){
  const rig=new T.Group();rig.scale.setScalar(sourceScale);rig.userData.workshopPhysicalEquipment=true;rig.userData.workshopEquipmentMetresToWorld=worldUnits;
  const hand=new T.Bone();rig.add(hand);
  const mount=createWeaponAttachment(T,hand,g.scene,{rightHand:id,presetRevision:100,sizePercent:100});
  rig.updateMatrixWorld(true);
  const length=g.scene.localToWorld(a.clone()).distanceTo(g.scene.localToWorld(z.clone()))/worldUnits;
  assert.ok(Math.abs(length-inches*.0254)<.0001,`${id}: ${length}m expected ${inches*.0254}m`);
  mount.detach();
 }
 console.log('PASS',id,inches,'inches in Workshop and combat scale');
}
