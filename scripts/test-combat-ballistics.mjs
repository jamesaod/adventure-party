import assert from 'node:assert/strict';
import vm from 'node:vm';
import {readFileSync} from 'node:fs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createRangedAim,rangedAimWeight} from '../js/combat-ranged-aim.mjs';
const source=readFileSync('js/combat-effect-animation.js','utf8'),c=vm.createContext({Math,performance:{now:()=>100},HEX_W:30,HEX_ROW:15*Math.sqrt(3),TACTICAL_FEET_PER_HEX:10,worldPointForHex:(x,y)=>({x:30*x+15*y,y:15*Math.sqrt(3)*y}),hexCenter:(x,y)=>({x:30*x+15*y,y:15*Math.sqrt(3)*y}),battlefieldProjectVector:p=>p});vm.runInContext(source,c);
for(const [speed,angle,time] of [[225,5.5,1.34],[160,11.08,1.91],[400,1.73,.75]]){
 const f=c.solveMissileFlight(300,4,4,speed);assert(Math.abs(f.angle*180/Math.PI-angle)<.02);assert(Math.abs(f.seconds-time)<.01);
 assert(Math.abs(f.speed*Math.cos(f.angle)*f.seconds-300)<1e-8);
 assert(Math.abs(4+f.speed*Math.sin(f.angle)*f.seconds-.5*f.gravity*f.seconds**2-4)<1e-8);
}
for(const end of [0,4,20]){const f=c.solveMissileFlight(100,4,end,225);assert(Math.abs(4+225*Math.sin(f.angle)*f.seconds-.5*f.gravity*f.seconds**2-end)<1e-8);}
assert.equal(c.solveMissileFlight(2000,0,0,160),null);
assert.equal(c.missileSpeedFeet({missileCatalogId:'crossbow-heavy'}),400);assert.equal(c.missileSpeedFeet({},'rock'),160);assert.equal(c.missileSpeedFeet({}),225);
assert.equal(c.missileDistanceFeet({x:0,y:0},{x:30,y:0}),300);
const fx={start:{x:0,y:0},end:{x:100,y:0},arcHeight:10,ballistic:true};assert.equal(c.missileArcAt(fx,.5),10);assert.equal(c.missileArcAt(fx,0),0);assert.equal(c.missileArcAt(fx,1),0);assert(c.missileAngleAt(fx,0)<0);assert(c.missileAngleAt(fx,1)>0);
// Rig: positive aim raises the shot; legs stay planted; state restores exactly.
const rig=new THREE.Group(),spine=new THREE.Bone(),chest=new THREE.Bone(),left=new THREE.Bone(),right=new THREE.Bone(),foot=new THREE.Bone();spine.name='Spine';chest.name='Chest';left.name='LeftHand';right.name='RightHand';foot.name='LeftFoot';rig.add(spine,foot);spine.add(chest);chest.add(left,right);left.position.set(0,1,1);right.position.set(0,1,0);rig.updateMatrixWorld(true);
const controller=createRangedAim(THREE,rig),unit={alive:true,sizeCategory:'medium',poseName:'windup',rangedAim:{angle:.2,started:0,releaseAt:2000}},original=spine.quaternion.clone(),footPosition=foot.getWorldPosition(new THREE.Vector3());
controller.apply(unit,1900,'bow');rig.updateMatrixWorld(true);assert(left.getWorldPosition(new THREE.Vector3()).y>right.getWorldPosition(new THREE.Vector3()).y);assert(foot.getWorldPosition(new THREE.Vector3()).distanceTo(footPosition)<1e-10);controller.restore();assert(spine.quaternion.equals(original));
for(const size of ['large','huge','gargantuan']){unit.sizeCategory=size;assert.equal(rangedAimWeight(unit,1900),0);controller.apply(unit,1900,'bow');assert(spine.quaternion.equals(original));}unit.sizeCategory='small';assert.equal(rangedAimWeight(unit,1900),1);assert.equal(rangedAimWeight(unit,2300),0);unit.alive=false;assert.equal(rangedAimWeight(unit,1900),0);
console.log('PASS ballistic speeds, launch/impact heights, range limits, tangent direction, Small/Medium aiming, planted feet, recovery and excluded sizes');

// Execute the actual arrow draw branch: one model silhouette and a one-pixel, six-arrow-length faded trail.
const engine=readFileSync('js/adventure-party.js','utf8');const begin=engine.indexOf('function drawProjectileFx(){'),end=engine.indexOf('function drawDragonBreathFx()',begin);let silhouettes=0,strokes=0;const gradients=[];
Object.assign(c,{projectileFx:{...fx,kind:'arrow',t:.25},ctx:{save(){},restore(){},beginPath(){},moveTo(){},lineTo(){},stroke(){strokes++;assert.equal(this.lineWidth,1);assert.equal(this.lineCap,'round');assert.equal(this.lineJoin,'round');},createLinearGradient(x1,y1,x2,y2){assert(Math.hypot(x2,y2)<1e-8,'Early trail ends at release');assert(Math.hypot(x2-x1,y2-y1)>0&&Math.hypot(x2-x1,y2-y1)<26,'Early trail grows rather than starting at full length');const stops=[];gradients.push(stops);return {addColorStop:(p,color)=>stops.push([p,color])};}},drawCombatArrowSilhouette(tail,tip){silhouettes++;assert.equal(tip.x,25);assert.equal(tip.y,-7.5);assert(tail.y>tip.y);}});vm.runInContext(engine.slice(begin,end),c);c.drawProjectileFx();assert.equal(silhouettes,1);assert.equal(strokes,1);assert.deepEqual(gradients[0],[[0,'rgba(214,198,156,0.5)'],[1,'rgba(214,198,156,0)']]);
c.projectileFx.kind='rock';Object.assign(c.ctx,{ellipse(){},fill(){}});c.ctx.stroke=function(){strokes++;};c.drawProjectileFx();assert.equal(gradients.length,2);assert.deepEqual(gradients[1],gradients[0]);console.log('PASS arrows/bolts and sling stones: 1px trails grow from release and fade to zero; shared arrow artwork and tangent retained');
