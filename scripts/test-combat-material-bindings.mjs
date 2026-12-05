import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {visitCombatMaterials} from '../js/combat-material-bindings.mjs';
import {bindLightingProfile} from '../js/combat-lighting-profile.mjs';
const root=new T.Group(),a=new T.MeshStandardMaterial(),b=new T.MeshStandardMaterial();
root.add(new T.Mesh(new T.BufferGeometry(),a),new T.Mesh(new T.BufferGeometry(),[a,b,a]));
let calls=0;visitCombatMaterials(root,()=>calls++);assert.equal(calls,4);
calls=0;visitCombatMaterials(root,()=>calls++,{unique:true});assert.equal(calls,2);
function state(){return [a,b].map(m=>[m.roughness,m.metalness,...m.userData.apMaterial.value.toArray(),...m.userData.apLight.value.toArray()]);}
const profiles=[{roughness:.9,metalness:.1,shieldSpecular:0,compression:1,diffuse:.7,snowReflectance:.8},{roughness:.3,metalness:.6,shieldSpecular:.5,compression:.2,diffuse:1.4,snowReflectance:.1}];
for(const p of profiles){visitCombatMaterials(root,m=>bindLightingProfile(m,p));const expected=state();visitCombatMaterials(root,m=>bindLightingProfile(m,p),{unique:true});assert.deepEqual(state(),expected);}
// A second actor must bind again, including when it borrows the same materials.
let visits=0;for(let actor=0;actor<2;actor++)visitCombatMaterials(root,()=>visits++,{unique:true});assert.equal(visits,4);
const c=new T.MeshStandardMaterial();root.children[0].material=c;visits=0;visitCombatMaterials(root,()=>visits++,{unique:true});assert.equal(visits,3);
assert.throws(()=>visitCombatMaterials(root,()=>{throw Error('draw failed');},{unique:true}));visits=0;visitCombatMaterials(root,()=>visits++,{unique:true});assert.equal(visits,3);
console.log('PASS draw-local material binding parity, actor isolation, changing attachments and failure recovery');
