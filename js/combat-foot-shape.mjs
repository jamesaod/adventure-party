import * as T from '../assets/vendor/three/three.module.min.js';
const shapes=new WeakMap();
// Cache mesh-derived foot bounds in bone-local coordinates, never joint length.
export function footShapeCorners(root,bone){
 if(shapes.has(bone))return shapes.get(bone);
 const bones=new Set();bone.traverse(n=>{if(n.isBone)bones.add(n);});
 const box=new T.Box3(),p=new T.Vector3(),inverse=bone.matrixWorld.clone().invert();
 root.traverseVisible(mesh=>{
  if(!mesh.isSkinnedMesh||mesh.userData.embeddedArrow)return;
  const g=mesh.geometry,indices=g.attributes.skinIndex,weights=g.attributes.skinWeight;
  if(!indices||!weights)return;
  const owned=mesh.skeleton.bones.map(b=>bones.has(b));mesh.skeleton.update();
  for(let i=0;i<g.attributes.position.count;i++){
   let weight=0;for(let j=0;j<4;j++)if(owned[indices.getComponent(i,j)])weight+=weights.getComponent(i,j);
   if(weight<.5)continue;
   mesh.getVertexPosition(i,p).applyMatrix4(mesh.matrixWorld).applyMatrix4(inverse);box.expandByPoint(p);
  }
 });
 const corners=[];if(!box.isEmpty())for(const x of [box.min.x,box.max.x])for(const y of [box.min.y,box.max.y])for(const z of [box.min.z,box.max.z])corners.push(new T.Vector3(x,y,z));
 shapes.set(bone,corners);return corners;
}
export function projectedFootShape(root,bone,project,angle,scale){
 const corners=footShapeCorners(root,bone);if(!corners.length)return null;
 const c=Math.cos(angle),s=Math.sin(angle),p=new T.Vector3();
 let loU=Infinity,hiU=-Infinity,loV=Infinity,hiV=-Infinity;
 for(const corner of corners){const q=project(p.copy(corner).applyMatrix4(bone.matrixWorld)),x=q.x/scale[0],y=q.y/scale[1],u=x*c+y*s,v=-x*s+y*c;loU=Math.min(loU,u);hiU=Math.max(hiU,u);loV=Math.min(loV,v);hiV=Math.max(hiV,v);}
 const u=(loU+hiU)/2,v=(loV+hiV)/2;
 return {length:hiU-loU,width:hiV-loV,x:(u*c-v*s)*scale[0],y:(u*s+v*c)*scale[1]};
}
