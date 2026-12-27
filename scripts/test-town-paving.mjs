import assert from 'node:assert/strict';
import {meadow} from '../js/timber-home.mjs';
import {paintCell} from '../js/exploration-authoring.mjs';
import {validateGround,groundKind} from '../js/exploration-ground.mjs';
import {placePaving} from '../js/town-paving.mjs';
import {Scene} from '../assets/vendor/three/three.module.min.js';
const m=meadow('paving','Paving');
for(const [x,kind] of [[3,'brick-road'],[4,'stone-courtyard']]){
 paintCell(m,x,5,'ground-'+kind);
 validateGround(m);
 assert.equal(groundKind(JSON.parse(JSON.stringify(m)),x,5),kind);
}
const scene=new Scene();
placePaving(scene,m,3,()=>true);
assert.equal(scene.children.length,16);
for(const mesh of scene.children){
 mesh.computeBoundingBox();
 assert.ok(mesh.boundingBox.min.y<0&&mesh.boundingBox.max.y<.06);
 assert.ok(mesh.instanceMatrix.array.every(Number.isFinite));
}
paintCell(m,3,5,'ground-auto');
assert.equal(groundKind(m,3,5),'grass');
console.log('Paving PASS');
