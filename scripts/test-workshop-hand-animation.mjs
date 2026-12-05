import assert from 'node:assert/strict';import fs from 'node:fs';import {registerHooks} from 'node:module';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createHandPose} from '../js/mob-workshop-hand-pose.mjs';import {correctHandClip} from './workshop-hand-animation.mjs';
registerHooks({resolve(s,c,next){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:next(s,c);}});
const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
const pack=JSON.parse(fs.readFileSync('data/mobs/wood-elf-archer.workshop-unit.json')),bytes=fs.readFileSync(pack.model.file);
const load=async()=> (await new GLTFLoader().register(()=>({name:'test',loadMaterial:()=>Promise.resolve(new THREE.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'')).scene;
const a=await load(),b=await load(),pose={wrist:[12,-8,5],curl:[45,55,60,65,30],axis:'z',opposition:14};
const authored=THREE.AnimationClip.parse(pack.draft.clips[0].data),baked=correctHandClip(THREE,b,authored.clone(),pose),ma=new THREE.AnimationMixer(a),mb=new THREE.AnimationMixer(b),hand=createHandPose(THREE);hand.bind(a);ma.clipAction(authored).play();mb.clipAction(baked).play();
let worst=0;for(const t of [0,.1,.37,.9,.1,.37]){hand.restore();ma.setTime(t);hand.apply(pose);mb.setTime(t);a.traverse(n=>{if(n.isBone){const other=b.getObjectByName(n.name);worst=Math.max(worst,n.quaternion.angleTo(other.quaternion));}});}
assert(worst<.001,String(worst));console.log('WORKSHOP_HAND_PASS original post-mixer versus baked keys, repeated-time drift: '+worst);
