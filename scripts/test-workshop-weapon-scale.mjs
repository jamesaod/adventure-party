import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createWeaponAttachment,studioWeapon,normalizeEquipment} from '../js/studio-equipment.mjs';
const near=(a,b,message)=>assert(Math.abs(a-b)<1e-6,message+': '+a+' != '+b);
function rig(units,factor,physical=true){const holder=new THREE.Group(),root=new THREE.Group(),hand=new THREE.Bone();holder.scale.setScalar(factor);root.scale.setScalar(1/units);root.userData.workshopPhysicalEquipment=physical;root.userData.workshopEquipmentMetresToWorld=factor;holder.add(root);root.add(hand);hand.position.set(.3*units,1.4*units,0);holder.updateMatrixWorld(true);return {holder,root,hand};}
const mesh=()=>new THREE.Mesh(new THREE.BoxGeometry(.2,1,.1),new THREE.MeshBasicMaterial());
for(const units of [1,100])for(const factor of [.4,.6389644553159685,2,64/3.048])for(const side of ['right','left']){
 const w=rig(units,1),c=rig(units,factor),settings={rightHand:'hand-axe',presetRevision:studioWeapon('hand-axe').presetRevision,sizePercent:125,position:[.02,.04,.01],rotation:[10,20,30]};
 const a=createWeaponAttachment(THREE,w.hand,mesh(),settings,{attachmentHand:side}),b=createWeaponAttachment(THREE,c.hand,mesh(),settings,{attachmentHand:side});
 const measure=x=>new THREE.Box3().setFromObject(x.model,true).getSize(new THREE.Vector3());
 for(const angle of [0,.7]){w.hand.rotation.y=c.hand.rotation.y=angle;w.holder.updateMatrixWorld(true);c.holder.updateMatrixWorld(true);const ws=measure(a),cs=measure(b);for(const axis of ['x','y','z'])near(cs[axis]/factor,ws[axis],'Same physical size in Workshop and combat');near(b.socket.getWorldPosition(new THREE.Vector3()).distanceTo(c.hand.getWorldPosition(new THREE.Vector3()))/factor,a.socket.getWorldPosition(new THREE.Vector3()).distanceTo(w.hand.getWorldPosition(new THREE.Vector3())),'Authored grip offset preserved');}
 b.update({...settings,sizePercent:150});near(b.socket.scale.x/a.socket.scale.x,150/125,'Size slider preserved');
}
// Old asset fits migrate once; edits using the current revision must survive.
const axePreset=studioWeapon('hand-axe');
const migrated=normalizeEquipment({rightHand:axePreset.id,presetRevision:axePreset.presetRevision-1,sizePercent:125});
assert.equal(migrated.sizePercent,axePreset.defaultSizePercent);
assert.equal(normalizeEquipment({...migrated,sizePercent:150}).sizePercent,150);
const legacy=rig(100,2,false),preset=studioWeapon('hand-axe'),a=createWeaponAttachment(THREE,legacy.hand,mesh(),{rightHand:'hand-axe',presetRevision:studioWeapon('hand-axe').presetRevision,sizePercent:100});near(a.socket.scale.x,preset.nativeScale,'Legacy Studio scale unchanged');
const source=readFileSync(new URL('../js/combat-workshop-unit.mjs',import.meta.url),'utf8');assert(source.indexOf('workshopEquipmentMetresToWorld=treeMetresToModel')<source.indexOf('await mountCombatEquipment'),'Combat calibration supplied before attachment');
console.log('Workshop weapon scale: both hands, metre/cm rigs, combat calibration, animation, authored offsets and legacy scale passed.');
