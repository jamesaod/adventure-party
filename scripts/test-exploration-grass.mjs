import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {Scene} from '../assets/vendor/three/three.module.min.js';
import {placeGrass,grassRoots,turfBuffer} from '../js/exploration-grass.mjs';
import blade from '../js/exploration-blade.mjs';
import {meadow,timberHome} from '../js/timber-home.mjs';
import {paintCell} from '../js/exploration-authoring.mjs';
assert.deepEqual(blade,JSON.parse(readFileSync('native/godot/generated/outdoor/grass.json')));
const map=timberHome(meadow('a','A'),{x:7,z:4},{x:9,z:6});
const roots=grassRoots(map,4,5);
assert.ok(roots.length>0);
assert.deepEqual(roots,grassRoots(map,4,5));
assert.equal(grassRoots(map,8,5).length,0);
for(const kind of ['brick-road','stone-courtyard','dirt','wood','stone','road','sidewalk']){
 paintCell(map,4,5,'ground-'+kind);assert.equal(grassRoots(map,4,5).length,0);
}
const start=performance.now(),scene=new Scene();
const n=placeGrass(scene,map,3,()=>true);
assert.ok(n>0);
for(const mesh of scene.children){
 const a=turfBuffer(mesh,{x:1,z:2},3);
 assert.equal(a.length,16*mesh.count);
 assert.ok(a.every(Number.isFinite));
 assert.ok(Math.abs(a[3]-mesh.instanceMatrix.array[12]+3)<.0001);
}
console.log('PASS',n,'tufts',scene.children.length,'batches',Math.round(performance.now()-start),'ms including packing');
