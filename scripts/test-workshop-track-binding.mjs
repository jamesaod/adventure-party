import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createWorkshopTrackBinder} from '../js/workshop-track-binding.mjs';
const root=new T.Group();for(let i=0;i<65;i++){const b=new T.Bone();b.name='bone.'+i;root.add(b);}
let visits=0;const traverse=root.traverse.bind(root);root.traverse=fn=>traverse(n=>{visits++;fn(n);});
const bind=createWorkshopTrackBinder(root);
for(let c=0;c<22;c++){
 const clip=new T.AnimationClip('clip',1,root.children.flatMap(b=>['position','quaternion','scale'].map(p=>({name:b.name+'.'+p}))));
 const expected=clip.tracks.map(t=>{const dot=t.name.lastIndexOf('.'),name=t.name.slice(0,dot);return root.children.find(b=>b.name===name).uuid+t.name.slice(dot);});
 bind(clip);assert.deepEqual(clip.tracks.map(t=>t.name),expected);
}
assert.equal(visits,66);assert.throws(()=>bind({tracks:[{name:'missing.position'}]}),/missing or ambiguous/);
const duplicate=new T.Bone();duplicate.name='bone.0';root.add(duplicate);
assert.throws(()=>createWorkshopTrackBinder(root)({tracks:[{name:'bone.0.position'}]}),/missing or ambiguous/);
const other=new T.Group(),otherBone=new T.Bone();otherBone.name='bone.1';other.add(otherBone);const clip={tracks:[{name:'bone.1.position'}]};createWorkshopTrackBinder(other)(clip);assert.equal(clip.tracks[0].name,otherBone.uuid+'.position');
console.log('PASS indexed track binding: 283140 -> 66 node visits for 22 clips/65 bones/3 tracks; identical targets, dotted names, missing/duplicate checks and rig isolation');
