import fs from 'node:fs';
import * as THREE from '../assets/vendor/three/three.module.min.js';
import {snowFootprints,createFootprintLayer} from '../js/combat-snow-footprints.mjs';
let mesh;
const renderer={getRenderTarget:()=>null,getClearColor:c=>c,getClearAlpha:()=>0,setRenderTarget(){},setClearColor(){},clear(){},render(scene){for(const m of scene.children)if(m.material.uniforms.bounds&&m.geometry.getAttribute('aspect'))mesh=m;}};
const layer=createFootprintLayer(renderer,new THREE.Vector4(-.2,-.2,.4,.4));
const contacts=[{x:0,z:0,angle:0,time:.1},{x:.02,z:.01,angle:.1,time:.15},{x:.04,z:.025,angle:.2,time:.2}];
for(let i=0;i<contacts.length;i++){const p=contacts[i],old=contacts[Math.max(0,i-1)];snowFootprints.push({x:p.x,y:p.z,fromX:old.x,fromY:old.z,scaleX:1,scaleY:1,angle:p.angle,footLength:.133,footWidth:.054,key:'test',depth:2/3});}
layer.update(0,true);
const g=mesh.geometry,positions=g.attributes.position.array,ratio=g.attributes.aspect.array,amount=g.attributes.strength.array;
const size=128,expected=[];
for(let y=0;y<size;y++)for(let x=0;x<size;x++){const px=-.2+(x+.5)*.4/size,py=-.2+(y+.5)*.4/size;let cut=0;for(let i=0;i<3;i++){const j=i*18,ax=positions[j],ay=positions[j+1],bx=positions[j+3],by=positions[j+4],cx=positions[j+6],cy=positions[j+7];const ex=bx-ax,ey=by-ay,fx=cx-bx,fy=cy-by;const u=2*((px-ax)*ex+(py-ay)*ey)/(ex*ex+ey*ey)-1,v=2*((px-bx)*fx+(py-by)*fy)/(fx*fx+fy*fy)-1;const r=Math.hypot(Math.max(Math.abs(u)*ratio[i*6]-(ratio[i*6]-1),0),v),t=Math.min(1,Math.max(0,(r-.65)/.35));cut=Math.max(cut,(1-t*t*(3-2*t))*amount[i*6]);}expected.push(Math.round(cut*255));}
fs.writeFileSync('native/godot/generated/snow-source-fixture.json',JSON.stringify({size,contacts,expected}));
console.log('SOURCE_FOOTPRINT_FIXTURE: actual browser geometry, capsule shader, 16384 samples');layer.dispose();
