import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {shareBodyGeometryArrays,makeBodyGeometryArraysPrivate} from '../js/combat-body-arrays.mjs';
function rig(){const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute([1,0,0],3));g.setAttribute('skinIndex',new T.Uint16BufferAttribute([0,0,0,0],4));g.setAttribute('skinWeight',new T.Float32BufferAttribute([1,0,0,0],4));g.morphAttributes.position=[new T.Float32BufferAttribute([2,0,0],3)];
 const bone=new T.Bone(),mesh=new T.SkinnedMesh(g,new T.MeshBasicMaterial());mesh.add(bone);mesh.bind(new T.Skeleton([bone]));const root=new T.Group();root.add(mesh);return {root,mesh,bone,g};}
const a=rig(),b=rig();shareBodyGeometryArrays(a.root);const report=shareBodyGeometryArrays(b.root);assert.ok(report.duplicateBytes>0);
assert.notEqual(a.g,b.g);assert.notEqual(a.g.attributes.position,b.g.attributes.position);assert.equal(a.g.attributes.position.array,b.g.attributes.position.array);assert.notEqual(a.mesh.skeleton,b.mesh.skeleton);assert.notEqual(a.mesh.morphTargetInfluences,b.mesh.morphTargetInfluences);
a.bone.position.y=3;b.bone.position.y=7;a.mesh.morphTargetInfluences[0]=.5;b.mesh.morphTargetInfluences[0]=0;a.root.updateMatrixWorld(true);b.root.updateMatrixWorld(true);a.mesh.skeleton.update();b.mesh.skeleton.update();
assert.equal(a.mesh.getVertexPosition(0,new T.Vector3()).y,3);assert.equal(b.mesh.getVertexPosition(0,new T.Vector3()).y,7);assert.equal(a.mesh.getVertexPosition(0,new T.Vector3()).x,1.5);assert.equal(b.mesh.getVertexPosition(0,new T.Vector3()).x,1);
let disposed=0;b.g.addEventListener('dispose',()=>disposed++);a.g.dispose();assert.equal(disposed,0);assert.equal(b.g.attributes.position.array[0],1);
a.g.setAttribute('effect',new T.Float32BufferAttribute([1],1));assert.equal(b.g.attributes.effect,undefined);
makeBodyGeometryArraysPrivate(a.g);a.g.attributes.position.setX(0,9);assert.equal(b.g.attributes.position.getX(0),1);assert.notEqual(a.g.morphAttributes.position[0].array,b.g.morphAttributes.position[0].array);
console.log('PASS body payload sharing, private bones/morphs/GPU attributes, disposal isolation and detach-before-write');
