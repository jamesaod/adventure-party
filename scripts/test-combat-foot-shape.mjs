import assert from 'node:assert/strict';
import * as T from '../assets/vendor/three/three.module.min.js';
import {projectedFootShape} from '../js/combat-foot-shape.mjs';
function rig(width,length){const root=new T.Group(),bone=new T.Bone(),toe=new T.Bone();bone.name='CC_Base_L_Foot';toe.position.z=100;bone.add(toe);root.add(bone);
const g=new T.BoxGeometry(width,.1,length);g.translate(0,0,.2);const count=g.attributes.position.count;g.setAttribute('skinIndex',new T.Uint16BufferAttribute(new Array(count*4).fill(0),4));g.setAttribute('skinWeight',new T.Float32BufferAttribute(Array.from({length:count*4},(_,i)=>i%4===0?1:0),4));const mesh=new T.SkinnedMesh(g,new T.MeshBasicMaterial());root.add(mesh);root.updateMatrixWorld(true);mesh.bind(new T.Skeleton([bone,toe]));return {root,bone,mesh};}
const project=p=>({x:p.x*10,y:p.z*7});const close=(a,b)=>assert(Math.abs(a-b)<1e-6,a+' != '+b);
for(const [width,length]of [[.2,.6],[.5,.6],[.7,1.4]]){
 const {root,bone,mesh}=rig(width,length);let reads=0;const get=mesh.getVertexPosition.bind(mesh);mesh.getVertexPosition=(...a)=>{reads++;return get(...a);};
 const a=projectedFootShape(root,bone,project,Math.PI/2,[10,7]);close(a.width,width);close(a.length,length);close(a.y,1.4);const firstReads=reads;
 root.scale.setScalar(3);root.updateMatrixWorld(true);const b=projectedFootShape(root,bone,project,Math.PI/2,[10,7]);close(b.width,width*3);close(b.length,length*3);assert.equal(reads,firstReads,'Mesh sampled once, cached corners follow rig transform');
 const zoom=p=>({x:p.x*20,y:p.z*14});const c=projectedFootShape(root,bone,zoom,Math.PI/2,[20,14]);close(c.width,b.width);close(c.length,b.length);
}
console.log('PASS independent mesh width/length, wide feet, giant scale, camera scale invariance, misleading toe joint and cached measurement');
