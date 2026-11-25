import {createFlailChainGeometry} from './flail-chain.mjs';
import {createFlailBodyContacts} from './flail-contact.mjs';
import {readFlailTuning,writeFlailTuning} from './flail-tuning.mjs';
import * as T from 'three';
import {TransformControls} from 'three/addons/controls/TransformControls.js';
import {OrbitControls} from 'three/addons/controls/OrbitControls.js';
import {bakeFlail} from './flail-bake.mjs?v=contact1';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
const $=id=>document.getElementById(id),view=$('view'),scene=new T.Scene();scene.background=new T.Color('#17232d');
const savedTuning=readFlailTuning();$('length').value=savedTuning.length;$('mass').value=savedTuning.mass;
const camera=new T.PerspectiveCamera(42,1,.01,100);camera.position.set(3,2.5,4);
const renderer=new T.WebGLRenderer({antialias:true});renderer.setPixelRatio(Math.min(devicePixelRatio,2));view.append(renderer.domElement);
const orbit=new OrbitControls(camera,renderer.domElement);orbit.target.set(0,1.2,0);orbit.update();
scene.add(new T.HemisphereLight(0xe5f3ff,0x554432,3));const light=new T.DirectionalLight(0xffffff,3);light.position.set(3,5,2);scene.add(light);scene.add(new T.GridHelper(8,32,0x587382,0x304653));
const wood=new T.MeshStandardMaterial({color:0x825633,roughness:.8}),steel=new T.MeshStandardMaterial({color:0x9badb5,metalness:.65,roughness:.35});
function rod(radius,mat){const m=new T.Mesh(new T.CylinderGeometry(radius,radius,1,10),mat);scene.add(m);return m}
const handle=new T.Group(),chain=new T.Mesh(createFlailChainGeometry(T),steel),ball=new T.Group();scene.add(handle,ball,chain);handle.scale.set(.55,1,.55);ball.scale.setScalar(.30);
const hand=new T.Mesh(new T.SphereGeometry(.065,12,8),new T.MeshStandardMaterial({color:0xe5ae72}));scene.add(hand);
let body,mixer,action,clip,gripBone,gripLocal,axisLocal,clips,grip,defaultGrip,readyPose=[],endPose=[];
const recoveryDuration=.65;
const gizmo=new TransformControls(camera,renderer.domElement);scene.add(gizmo.getHelper());gizmo.setSpace('local');gizmo.setSize(.85);
let bake,trail,playing=false,time=0,last=performance.now();
function rodPose(mesh,a,b){const av=new T.Vector3(...a),bv=new T.Vector3(...b),d=bv.clone().sub(av);mesh.position.copy(av).add(bv).multiplyScalar(.5);mesh.scale.y=Math.max(.00001,d.length());mesh.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),d.normalize())}
function display(p){rodPose(handle,p.hand,p.tip);const toward=new T.Vector3(...p.tip).sub(new T.Vector3(...p.ball)).normalize();const eye=new T.Vector3(...p.ball).addScaledVector(toward,.135);rodPose(chain,p.tip,eye.toArray());ball.position.fromArray(p.ball);ball.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),toward);hand.position.fromArray(p.hand)}
function sample(t){const frames=bake.frames,i=Math.min(frames.length-2,Math.floor(t*bake.settings.fps)),a=frames[i],b=frames[i+1],f=Math.min(1,Math.max(0,(t-a.t)/(b.t-a.t)));return Object.fromEntries(['hand','tip','ball'].map(k=>[k,a[k].map((v,j)=>v+(b[k][j]-v)*f)]))}
function show(){poseBody(time);display(sample(time));$('time').value=time;$('timeValue').textContent=time.toFixed(2)+' s'}
function poseBody(t){action.time=Math.max(0,Math.min(clip.duration-0.000001,t-.75));mixer.update(0);
 const x=Math.max(0,Math.min(1,(t-(.75+clip.duration))/recoveryDuration)),w=x*x*x*(x*(x*6-15)+10);
 if(t>=.75+clip.duration)readyPose.forEach(([bone,p,q,s],i)=>{bone.position.copy(endPose[i][1]).lerp(p,w);bone.quaternion.copy(endPose[i][2]).slerp(q,w);bone.scale.copy(endPose[i][3]).lerp(s,w)});
 body.updateMatrixWorld(true)}
function handPose(t){poseBody(t);const axis=new T.Vector3(0,1,0).applyQuaternion(grip.getWorldQuaternion(new T.Quaternion())).normalize(),center=grip.getWorldPosition(new T.Vector3());return {hand:center.clone().addScaledVector(axis,-.08).toArray(),tip:center.clone().addScaledVector(axis,.47).toArray()}}
function build(){if(!body)return;playing=false;$('play').textContent='Play bake';mixer.stopAllAction();clip=clips.find(c=>c.name===$('attack').value);if(!clip)throw Error('Missing attack');action=mixer.clipAction(clip);action.setLoop(T.LoopOnce,1);action.clampWhenFinished=true;action.play();action.time=0;mixer.update(0);readyPose=[];body.traverse(o=>{if(o.isBone)readyPose.push([o,o.position.clone(),o.quaternion.clone(),o.scale.clone()])});action.time=clip.duration-.000001;mixer.update(0);endPose=readyPose.map(([o])=>[o,o.position.clone(),o.quaternion.clone(),o.scale.clone()]);
 writeFlailTuning({length:+$('length').value,mass:+$('mass').value});$('massValue').textContent=$('mass').value+' kg';const bodyContacts=createFlailBodyContacts(T,body);bake=bakeFlail({groundY:0,ballRadius:.15,collidersAt:()=>bodyContacts(),length:+$('length').value,mass:+$('mass').value,poseAt:handPose,totalSeconds:.75+clip.duration+recoveryDuration+.25,recoveryStart:.75+clip.duration,recoveryDuration});bake.source={library:'Kevin melee',file:'.local/kevin-animations/melee-M-00.glb',clip:clip.name,leadIn:.75,recoveryDuration,grip:{position:grip.position.toArray(),quaternion:grip.quaternion.toArray(),space:'right-hand-local'}};
 $('lengthValue').textContent=bake.settings.length+' m';$('time').max=bake.frames.at(-1).t;
 if(trail){scene.remove(trail);trail.geometry.dispose();trail.material.dispose()}trail=new T.Line(new T.BufferGeometry().setFromPoints(bake.frames.map(f=>new T.Vector3(...f.ball))),new T.LineBasicMaterial({color:0x55bebb,transparent:true,opacity:.5}));scene.add(trail);trail.visible=$('trail').checked;time=0;show();$('status').textContent=`${clip.name}: ${bake.frames.length} baked frames. Playback ready.`;window.flailBake=bake;
}
$('bake').onclick=build;for(const id of ['length','mass','attack'])$(id).onchange=build;
$('play').onclick=()=>{if(time>=bake.frames.at(-1).t)time=0;playing=!playing;$('play').textContent=playing?'Pause':'Play bake'};
$('ready').onclick=()=>{playing=false;time=0;show();$('play').textContent='Play bake'};
$('time').oninput=()=>{playing=false;time=+$('time').value;show();$('play').textContent='Play bake'};
$('trail').onchange=()=>trail.visible=$('trail').checked;
$('export').onclick=()=>{const url=URL.createObjectURL(new Blob([JSON.stringify(bake)],{type:'application/json'})),a=document.createElement('a');a.href=url;a.download='flail-swing-bake.json';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)};
new ResizeObserver(()=>{camera.aspect=view.clientWidth/view.clientHeight;camera.updateProjectionMatrix();renderer.setSize(view.clientWidth,view.clientHeight)}).observe(view);
renderer.setAnimationLoop(()=>{const now=performance.now(),dt=Math.min(.1,(now-last)/1000);last=now;if(playing){time=Math.min(bake.frames.at(-1).t,time+dt*+$('speed').value);show();if(time>=bake.frames.at(-1).t){playing=false;$('play').textContent='Play bake'}}renderer.render(scene,camera)});

async function loadBody(){
 for(const e of document.querySelectorAll('button,input,select'))e.disabled=true;$('status').textContent='Loading Kevin test body and attacks…';
 const loader=new GLTFLoader();const [g,h,head]=await Promise.all([loader.loadAsync('.local/kevin-animations/melee-M-00.glb'),loader.loadAsync('assets/models/weapons/flail-pieces/handle-128.glb'),loader.loadAsync('assets/models/weapons/flail-pieces/head-128.glb')]);handle.add(h.scene);ball.add(head.scene);body=g.scene;clips=g.animations;scene.add(body);
 const box=new T.Box3().setFromObject(body);const height=box.max.y-box.min.y;body.scale.multiplyScalar(1.8/height);body.updateMatrixWorld(true);const scaled=new T.Box3().setFromObject(body);body.position.y-=scaled.min.y;body.updateMatrixWorld(true);
 body.traverse(o=>{if(o.isMesh){o.material=new T.MeshStandardMaterial({color:0x748b9e,roughness:.85});}});
 gripBone=body.getObjectByName('B-handR');if(!gripBone)throw Error('Right hand missing');
 const index=body.getObjectByName('B-indexFinger01R'),ring=body.getObjectByName('B-ringFinger01R');if(!index||!ring)throw Error('Grip references missing');
 const ip=index.getWorldPosition(new T.Vector3()),rp=ring.getWorldPosition(new T.Vector3()),wp=gripBone.getWorldPosition(new T.Vector3());gripLocal=gripBone.worldToLocal(ip.clone().add(rp).multiplyScalar(.5).lerp(wp,.25));axisLocal=ip.sub(rp).normalize().applyQuaternion(gripBone.getWorldQuaternion(new T.Quaternion()).invert());
 grip=new T.Group();grip.name='FlailGrip';gripBone.add(grip);grip.position.copy(gripLocal);grip.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),axisLocal);defaultGrip={position:grip.position.clone(),quaternion:grip.quaternion.clone()};gizmo.attach(grip);
 mixer=new T.AnimationMixer(body);hand.visible=false;for(const e of document.querySelectorAll('button,input,select'))e.disabled=false;build();
 window.flailRig={body,handPose,grip,gizmo,handle,ball,getClip:()=>clip};
}
loadBody().catch(e=>{$('status').textContent='Could not load test body: '+e.message;console.error(e)});


function rebakeAtCurrentTime(){const t=time;build();time=Math.min(t,bake.frames.at(-1).t);show()}
gizmo.addEventListener('dragging-changed',e=>{orbit.enabled=!e.value;if(e.value){playing=false;$('play').textContent='Play bake';}else if(grip)rebakeAtCurrentTime()});
gizmo.addEventListener('objectChange',()=>{if(!grip||!bake)return;const p=handPose(time),old=sample(time);display({...p,ball:old.ball});$('status').textContent='Adjusting grip — release to rebake.';});
$('gizmoMode').onchange=()=>gizmo.setMode($('gizmoMode').value);
$('gizmoSpace').onchange=()=>gizmo.setSpace($('gizmoSpace').value);
$('gizmoVisible').onchange=()=>{gizmo.getHelper().visible=$('gizmoVisible').checked;gizmo.enabled=$('gizmoVisible').checked};
$('resetFit').onclick=()=>{grip.position.copy(defaultGrip.position);grip.quaternion.copy(defaultGrip.quaternion);rebakeAtCurrentTime()};
window.addEventListener('keydown',e=>{if(/INPUT|SELECT|TEXTAREA/.test(e.target.tagName)||e.ctrlKey||e.metaKey||e.altKey)return;const mode={w:'translate',e:'rotate'}[e.key.toLowerCase()];if(mode){$('gizmoMode').value=mode;gizmo.setMode(mode)}});
