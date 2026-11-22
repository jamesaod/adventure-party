import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {captureDirectUnit} from '../js/combat-direct-units.mjs';
import {settledModelCrop} from '../js/combat-settled-model-crop.mjs';
// A pose moving beyond an already-computed bind-pose box reproduces the crop failure.
const mesh=new T.Mesh(new T.BoxGeometry(1,4,1),new T.MeshStandardMaterial());mesh.geometry.computeBoundingBox();
const original=mesh.getVertexPosition.bind(mesh);mesh.getVertexPosition=(i,p)=>{original(i,p);p.z+=p.y*3;p.y*=.15;return p;};
const root=new T.Group();root.add(mesh);const camera=new T.OrthographicCamera(-3,3,4,-4,.1,100);camera.position.set(0,12,16);camera.lookAt(0,0,0);camera.updateMatrixWorld(true);
const captured=captureDirectUnit(root,camera,{shareTextures:true}),g=captured.group.children[0].geometry;
assert(g.boundingBox.max.z>6,'Capture must rebuild posed bounds, not retain the bind-pose box');
const opts={x:400,y:300,width:200,height:240,anchor:{x:.5,y:.8}};
for(let angle=0;angle<Math.PI*2;angle+=Math.PI/6){captured.group.rotation.y=angle;const crop=settledModelCrop(captured.group,camera,opts);for(let i=0;i<g.attributes.position.count;i++){const p=new T.Vector3().fromBufferAttribute(g.attributes.position,i).applyMatrix4(captured.group.children[0].matrixWorld).project(camera);const x=opts.x-100+(p.x+1)*100,y=opts.y-192+(1-p.y)*120;assert(x>=crop.x&&x<=crop.x+crop.width&&y>=crop.y&&y<=crop.y+crop.height);}}
console.log('PASS posed corpse capture rebuilds bounds and contains every vertex through a full rotation');
