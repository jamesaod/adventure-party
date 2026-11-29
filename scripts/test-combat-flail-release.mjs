import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {createFlailVisual} from '../js/flail-visual.mjs';
import {createFlailRelease} from '../js/combat-flail-release.mjs';
const group=new T.Group(),hand=new T.Group(),model=new T.Group();group.add(hand);hand.add(model);hand.position.set(.4,1.4,.1);hand.rotation.z=.3;
const handle=new T.Mesh(new T.CylinderGeometry(.03,.03,.47),new T.MeshBasicMaterial());handle.position.y=.235;model.add(handle);
for(const [name,g]of [['FlailHead',new T.SphereGeometry(.15)],['FlailChain',new T.CylinderGeometry(.02,.02,.365)]]){const mesh=new T.Mesh(g,new T.MeshBasicMaterial());mesh.name=name;model.add(mesh);}
const visual=createFlailVisual(T,model),release=createFlailRelease(T,{model,group,visual,length:.5,metresToWorld:1});
const original=model.matrix.clone(),record=release.capture();assert.equal(model.parent,hand);
release.apply(record,1);group.updateMatrixWorld(true);assert.equal(model.parent,group);
const axis=new T.Vector3(0,1,0).applyQuaternion(model.quaternion);assert(Math.abs(axis.y)<1e-6,'Handle lies flat');
const box=new T.Box3().setFromObject(model);assert(box.min.y>=-.00001,'No ground penetration');assert(box.max.y<.4,'No upright head or handle');
const final=model.matrixWorld.clone();release.apply(record,.5);release.apply(record,1);group.updateMatrixWorld(true);assert.deepEqual(model.matrixWorld.elements,final.elements,'Stateless across render passes');
release.restore();model.updateMatrix();assert.equal(model.parent,hand);assert.deepEqual(model.matrix.elements,original.elements,'Living shared-rig actor gets original attachment');
hand.position.x=-2;release.apply(record,1);group.updateMatrixWorld(true);assert.deepEqual(model.matrixWorld.elements,final.elements,'Released weapon is independent of hand movement');release.restore();
console.log('PASS flail lies flat above ground, releases from hand, deterministic sampling and living-actor restoration');
