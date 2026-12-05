import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {registerHooks} from 'node:module';
import * as T from '../assets/vendor/three/three.module.min.js';
import {referenceWeaponFit} from '../js/reference-weapon-fit.mjs';
import {retargetKevinClip} from '../js/kevin-animation-retarget.mjs';
import {createWeaponAttachment,studioWeapon,findRightHand,solveTwoHandedGrip} from '../js/studio-equipment.mjs';
registerHooks({resolve(s,c,n){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:n(s,c)}});
const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
async function load(path){const b=readFileSync(path);return new GLTFLoader().register(()=>({name:'test-material',loadMaterial:()=>Promise.resolve(new T.MeshStandardMaterial())})).parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength),'')}
const source=await load('.local/kevin-animations/melee-M-01.glb'),results=[];
for(const id of ['orc-warrior','wood-elf-archer']){
 const pkg=JSON.parse(readFileSync('data/mobs/'+id+'.workshop-unit.json')),g=await load(pkg.model.file),model=g.scene;
 model.userData.workshopPhysicalEquipment=true;
 for(const wid of ['spear-1','voulge-guisarme-1']){
  const w=studioWeapon(wid),fit=referenceWeaponFit(T,model,w);assert.ok(fit,id+' has palm landmarks');
  const weapon=await load(w.file),attachment=createWeaponAttachment(T,findRightHand(model),weapon.scene,fit);
  for(const name of ['CombatIdlePolearm01','AttackPolearm01','AttackPolearm02','AttackPolearm03','AttackPolearm04']){
   const src=source.animations.find(c=>c.name.includes(name));assert.ok(src,name);
   const clip=retargetKevinClip(T,src,source.scene,model),mixer=new T.AnimationMixer(model),action=mixer.clipAction(clip);action.play();let max=0;
   for(let i=0;i<=60;i++){
    mixer.setTime(clip.duration*i/61);model.updateMatrixWorld(true);
    const saved=[];model.traverse(b=>{if(b.isBone)saved.push([b,b.quaternion.clone()])});
    const r=solveTwoHandedGrip(T,{model,attachment:{...attachment,weapon:{...attachment.weapon,handsRequired:2}}});assert.ok(Number.isFinite(r.error));max=Math.max(max,r.error);
    for(const [b,q]of saved)b.quaternion.copy(q);
   }
   if(/Idle|01$|03$/.test(name))assert.ok(max<.01,`${id} ${name} support error ${max}`);results.push({id,wid,name,maxSupportError:max,review:max>.01?'needs animation-specific review':'contact pass'});mixer.stopAllAction();mixer.uncacheRoot(model);
  }
  attachment.detach();
 }
}
writeFileSync('work/weapon-size-reference/grip-validation.json',JSON.stringify(results,null,2));console.log(results);
