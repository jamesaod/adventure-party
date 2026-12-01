import assert from 'node:assert/strict';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {createProjectedShadowPass} from '../js/combat-projected-shadows.mjs';
globalThis.VideoFrame??=class VideoFrame {};
const material=m=>Array.isArray(m.material)?m.material[0]:m.material;
const captures=[];const renderer={render(scene){if(scene.children[0]&&material(scene.children[0]).uniforms.bonePalette)captures.push(scene.children.map(m=>({texture:material(m).uniforms.bonePalette.value,data:Array.from(material(m).uniforms.bonePalette.value.image.data)})));},getRenderTarget:()=>null,setRenderTarget(){},getClearColor:c=>c,getClearAlpha:()=>1,setClearColor(){},clear(){},getDrawingBufferSize:v=>v.set(100,100)};
const pass=createProjectedShadowPass({renderer,camera:{},texture:image=>image.isTexture?image:({image}),flush(){},getView:()=>({matrix:[1,0,0,1,0,0],anchor:{x:0,y:0},zoom:1,width:100,height:100}),onPaint(){}});
const geometry=new THREE.BoxGeometry(1,1,1),matrix=new THREE.Matrix4(),image={width:1,height:1};
function frame(values){pass.begin();pass.receiver({image,bounds:[0,0,1,1]});for(const value of values){const bones=new Float32Array(value.length||16).fill(value.number??value);pass.queueModel({capture:{parts:[{geometry,matrix,bones,groups:[{start:0,count:36}]}],camera:matrix},transform:matrix.elements,light:{id:'lamp',vector:[0,2,0,1]},scale:[1,1,1],opacity:.3});}pass.flush();pass.end();return captures.at(-1);}
const a=frame([1,2]),b=frame([3,4]);assert.notEqual(a[0].texture,a[1].texture,'Actors never share mutable texture storage in one frame');assert.equal(b[0].texture,a[0].texture);assert.equal(b[1].texture,a[1].texture);assert(b[0].data.every(v=>v===3));assert(b[1].data.every(v=>v===4));
let disposed=0;for(const p of b)p.texture.addEventListener('dispose',()=>disposed++);frame([5]);assert.equal(disposed,1,'Unused storage is released');const different=frame([{length:32,number:6}]);assert.notEqual(different[0].texture,b[0].texture,'Different skeleton sizes require separate storage');assert.equal(disposed,2);pass.dispose();
console.log('PASS prior-frame palette storage reuse, same-frame actor isolation, pose uploads, size changes and unused texture disposal');
