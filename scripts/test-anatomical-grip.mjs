import assert from 'node:assert/strict';
import fs from 'node:fs';import {registerHooks} from 'node:module';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createHandPose,GRIP_PRESETS} from '../js/mob-workshop-hand-pose.mjs';
import {correctHandClip} from './workshop-hand-animation.mjs';
registerHooks({resolve(s,c,n){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:n(s,c)}});
const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
for(const id of ['orc-warrior','wood-elf-archer']){
 const pack=JSON.parse(fs.readFileSync('data/mobs/'+id+'.workshop-unit.json')),bytes=fs.readFileSync(pack.model.file);
 const load=async()=> (await new GLTFLoader().register(()=>({name:'test',loadMaterial:()=>Promise.resolve(new T.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'')).scene;
 for(const preset of ['shaft','tight']){
  const a=await load(),b=await load(),pose={axis:'anatomical',curl:GRIP_PRESETS[preset]},hand=createHandPose(T);hand.bind(a);
  const source=T.AnimationClip.parse(pack.draft.clips[0].data),baked=correctHandClip(T,b,source.clone(),pose),ma=new T.AnimationMixer(a),mb=new T.AnimationMixer(b);
  ma.clipAction(source).play();mb.clipAction(baked).play();
  let worst=0;
  for(const time of [0,.1,.37,.9,.1,.37]){
   hand.restore();ma.setTime(time);hand.apply(pose);mb.setTime(time);
   a.traverse(n=>{if(n.isBone){const other=b.getObjectByName(n.name);worst=Math.max(worst,n.quaternion.clone().normalize().angleTo(other.quaternion.clone().normalize()));assert(n.position.distanceTo(other.position)<.001)}});
  }
  assert(worst<.001,id+' '+preset+' baked/live mismatch '+worst);
  console.log('ANATOMICAL_GRIP_PASS',id,preset,worst);
 }
}
