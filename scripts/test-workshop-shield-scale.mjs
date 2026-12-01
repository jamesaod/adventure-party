import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createShieldAttachment,studioShield} from '../js/studio-shield.mjs';
function attachment(units,factor=1,physical=true){const root=new THREE.Group(),hand=new THREE.Bone();root.scale.setScalar(factor/units);root.userData.workshopPhysicalEquipment=physical;root.userData.workshopEquipmentMetresToWorld=factor;root.add(hand);root.updateMatrixWorld(true);const a=createShieldAttachment(THREE,hand,new THREE.Mesh(new THREE.BoxGeometry(1,1,.1),new THREE.MeshBasicMaterial()),{leftHandShield:'shield-orc'});return {root,hand,a};}
const near=(a,b)=>assert.ok(Math.abs(a-b)<1e-6,`${a} != ${b}`);
for(const units of [1,100])for(const factor of [1,.6389644553159685,64/3.048]){
 const {root,hand,a}=attachment(units,factor);near(a.socket.getWorldScale(new THREE.Vector3()).x,studioShield('shield-orc').nativeScale*factor);
 for(const angle of [0,.8]){hand.rotation.y=angle;root.updateMatrixWorld(true);near(a.socket.getWorldScale(new THREE.Vector3()).x,studioShield('shield-orc').nativeScale*factor);}
 a.update({leftHandShield:'shield-orc',presetRevision:1,sizePercent:150});near(a.socket.getWorldScale(new THREE.Vector3()).x,studioShield('shield-orc').nativeScale*factor*1.5);
}
const {a}=attachment(100,1,false);near(a.socket.scale.x,studioShield('shield-orc').nativeScale);
console.log('Shield physical scale: metre/cm rigs, combat calibration, animation, size slider and legacy attachment passed');
