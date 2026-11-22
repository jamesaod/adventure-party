import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {settledModelCrop} from '../js/combat-settled-model-crop.mjs';
const root=new T.Group(),mesh=new T.Mesh(new T.BoxGeometry(1,.4,2.5),new T.MeshBasicMaterial());mesh.position.set(.2,.2,1);root.add(mesh);
const camera=new T.OrthographicCamera(-1,1,1.25,-1.25,.01,100);camera.position.set(0,6,8);camera.lookAt(0,1,0);camera.updateMatrixWorld(true);
const options={x:500,y:400,width:120,height:150,anchor:{x:.5,y:.8}};
let area=0,count=0;
for(let angle=0;angle<360;angle+=15)for(const slope of [-.2,0,.2]){
 root.rotation.set(slope,angle*Math.PI/180,0);const crop=settledModelCrop(root,camera,options);assert(crop);
 for(let i=0;i<mesh.geometry.attributes.position.count;i++){const p=new T.Vector3().fromBufferAttribute(mesh.geometry.attributes.position,i).applyMatrix4(mesh.matrixWorld).project(camera),x=options.x-options.width*options.anchor.x+(p.x+1)*options.width/2,y=options.y-options.height*options.anchor.y+(1-p.y)*options.height/2;assert(x>=crop.x&&x<=crop.x+crop.width);assert(y>=crop.y&&y<=crop.y+crop.height);}
 area+=crop.width*crop.height;count++;
}
assert(area/count<options.width*options.height*9*.5,'Tight crop avoids blanket 9x render area');
assert.equal(settledModelCrop(new T.Group(),camera,options),null);
console.log('PASS settled pose crop: rotations, slopes, vertex containment, empty fallback and reduced area');
