import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {updateSurfaceBuffers} from '../js/combat-render-cache.mjs';
const faces=[{points:[{x:2,y:3,elevation:1},{x:20,y:4},{x:19,y:23},{x:0,y:18}],uv:[[0,0],[1,0],[1,1],[0,1]],snowEligible:1,multiply:[.4,.8,.6],boost:[.1,0,.2],lightPoints:[[1,2,3],[4,5,6],[7,8,9],[10,11,12]]}];
for(const shadow of [false,true])for(const divisions of [1,3]){
 const ordinary=new THREE.BufferGeometry(),native=new THREE.BufferGeometry(),update=g=>updateSurfaceBuffers(g,faces,THREE,()=>{},shadow,divisions,divisions>1,g===native);
 const compare=()=>{assert.deepEqual(native.index?.array,ordinary.index?.array);for(const [name,a] of Object.entries(ordinary.attributes)){const b=native.attributes[name];assert.equal(b.count,a.count);for(let i=0;i<a.count;i++)for(let c=0;c<a.itemSize;c++)assert.equal(b.getComponent(i,c),a.getComponent(i,c),name);}};
 update(ordinary);update(native);compare();assert.equal(new Set(Object.values(native.attributes).map(a=>a.data)).size,1);
 const data=native.attributes.position.data,version=data.version;update(native);assert.equal(data.version,version,'unchanged faces do not upload');
 faces[0].points[1].x+=.25;faces[0].multiply[2]+=.1;update(ordinary);update(native);compare();assert.ok(data.version>version);
 faces._surfaceRevision=1;update(native);const retained=data.version;update(native);assert.equal(data.version,retained);delete faces._surfaceRevision;
 ordinary.dispose();native.dispose();
}
console.log('PASS interleaved terrain attributes, indexed snow, shadows, mutations and cached uploads');
