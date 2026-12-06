import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {registerHooks} from 'node:module';
import * as T from '../assets/vendor/three/three.module.min.js';
import {referenceWeaponFit} from '../js/reference-weapon-fit.mjs';
import {studioWeapon,findWeaponHand,findLeftHand} from '../js/studio-equipment.mjs';
export async function referenceProp({repo,bytes,draft,slot}){
 const weapon=studioWeapon(draft.equipment[slot]);
 if(!['main','off','shield'].includes(slot)||draft.equipment[slot]==='none')throw Error('Select a hand weapon or shield for a Kevin reference.');
 const id=draft.equipment[slot];
 let name=slot==='shield'?'Human_Shield':/bow/.test(id)?'HumanArcher_Bow':/spear|voulge|polearm|halberd|guisarme/.test(id)?'Human_Polearm':/greatsword|two.*sword/.test(id)?'Human_Greatsword':/dagger/.test(id)?'Human_Dagger':/sword/.test(id)?'Human_Sword':/axe|hammer|mace|club/.test(id)?'Human_Warhammer':null;
 if(!name)throw Error('Kevin’s library has no mapped reference mesh for this item.');
 registerHooks({resolve(s,c,n){return s==='three'?{url:new URL('../assets/vendor/three/three.module.min.js',import.meta.url).href,shortCircuit:true}:n(s,c)}});
 const {GLTFLoader}=await import('../assets/vendor/three/addons/loaders/GLTFLoader.js');
 const model=(await new GLTFLoader().register(()=>({name:'headless',loadMaterial:()=>Promise.resolve(new T.MeshStandardMaterial())})).parseAsync(bytes.buffer.slice(bytes.byteOffset,bytes.byteOffset+bytes.byteLength),'')).scene;
 model.updateMatrixWorld(true);
 const referenceWeapon={...(weapon||{}),id:'longsword-1',attachmentHand:slot==='shield'?'left':weapon?.attachmentHand};
 const fit=referenceWeaponFit(T,model,referenceWeapon,slot==='shield'?'off':slot);
 if(!fit)throw Error('Reference mesh requires anatomical finger landmarks.');
 const bone=slot==='off'||slot==='shield'?findLeftHand(model):findWeaponHand(model,referenceWeapon);
 const scale=new T.Box3().setFromObject(model,true).getSize(new T.Vector3()).y/draft.height;
 const rotation=new T.Quaternion().setFromEuler(new T.Euler(...fit.rotation.map(T.MathUtils.degToRad),'XYZ'));
 const matrix=new T.Matrix4().compose(new T.Vector3(...fit.position),rotation,new T.Vector3(scale,scale,scale));
 const file=path.join(repo,'assets/models/kevin-reference',name+'.glb'),data=await fs.readFile(file);
 return {file,sha256:createHash('sha256').update(data).digest('hex'),bone:bone.name,matrix:matrix.toArray(),name:name.replace('HumanArcher_','Kevin ').replace('Human_','Kevin '),originalMetres:true};
}
