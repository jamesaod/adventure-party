import * as T from '../assets/vendor/three/three.module.min.js';
export const EMBEDDED_ARROW_LIMIT=8;
// Per-entity attachments, with a bounded display pool on each shared rig.
export function createEmbeddedArrowSystem(makeArrow){
 const states=new WeakMap(),pools=new WeakMap();let sequence=0;
 const revision=entity=>states.get(entity)?.revision||0;
 function clear(entity){states.delete(entity);}
 function add(root,entity,hit,direction,length){
  if(!entity||!hit?.object||!(length>0)||direction.lengthSq()<1e-12)return false;
  root.updateMatrixWorld(true);
  let anchor=hit.object;
  if(anchor.isSkinnedMesh&&hit.face){
   const indices=anchor.geometry.attributes.skinIndex,weights=anchor.geometry.attributes.skinWeight,scores=new Map();
   if(indices&&weights)for(const vertex of [hit.face.a,hit.face.b,hit.face.c])for(let j=0;j<4;j++){
    const index=indices.getComponent(vertex,j);scores.set(index,(scores.get(index)||0)+weights.getComponent(vertex,j));
   }
   const strongest=[...scores].sort((a,b)=>b[1]-a[1])[0];
   if(strongest)anchor=anchor.skeleton.bones[strongest[0]]||anchor;
  }
  const d=direction.clone().normalize(),position=hit.point.clone().addScaledVector(d,-length*.85);
  const world=new T.Matrix4().compose(position,new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),d),new T.Vector3(length,length,length));
  const local=new T.Matrix4().copy(anchor.matrixWorld).invert().multiply(world);
  const state=states.get(entity)||{entries:[],revision:0};
  const path=[];for(let node=anchor;node&&node!==root;node=node.parent)path.unshift(node.parent.children.indexOf(node));
  state.entries.push({root,anchor,name:anchor.name,path,local});if(state.entries.length>EMBEDDED_ARROW_LIMIT)state.entries.shift();
  state.revision=++sequence;states.set(entity,state);return true;
 }
 function sync(root,entity){
  let pool=pools.get(root);const state=states.get(entity);
  if(!pool&&!state)return;
  if(!pool){pool=[];pools.set(root,pool);}
  for(const arrow of pool)arrow.visible=false;
  if(!state)return;
  root.updateMatrixWorld(true);const inverse=root.matrixWorld.clone().invert();
  state.entries.forEach((entry,i)=>{
   const anchor=entry.root===root?entry.anchor:(entry.name?root.getObjectByName(entry.name):null)||entry.path.reduce((node,index)=>node?.children[index],root);
   if(!anchor)return;
   if(!pool[i]){const arrow=makeArrow();arrow.name='EmbeddedArrow';arrow.userData.embeddedArrow=true;arrow.matrixAutoUpdate=false;root.add(arrow);pool[i]=arrow;}
   const arrow=pool[i];arrow.matrix.copy(inverse).multiply(anchor.matrixWorld).multiply(entry.local);arrow.visible=true;arrow.updateMatrixWorld(true);
  });
 }
 return {add,sync,clear,revision};
}
export function findEmbeddedArrowHit(root,camera,ndc,direction,random=Math.random){
 const meshes=[];root.updateMatrixWorld(true);
 root.traverseVisible(o=>{
  if(!o.isMesh||[o.material].flat().every(m=>m?.visible===false))return;
  for(let p=o;p;p=p.parent)if(p.userData.embeddedArrow||p.userData.drawnArrow||p.userData.corpseSnowShell)return;
  if(o.isSkinnedMesh){o.skeleton.update();o.computeBoundingSphere();o.computeBoundingBox();}
  meshes.push(o);
 });
 if(!meshes.length)return null;
 const ray=new T.Raycaster();camera.updateMatrixWorld(true);ray.setFromCamera(ndc,camera);
 const visible=ray.intersectObjects(meshes,false)[0];
 const bounds=new T.Box3();for(const mesh of meshes){if(!mesh.geometry.boundingBox)mesh.geometry.computeBoundingBox();bounds.union((mesh.isSkinnedMesh?mesh.boundingBox:mesh.geometry.boundingBox).clone().applyMatrix4(mesh.matrixWorld));}
 // Sample the body's silhouette as seen from the shooter, not the camera.
 // The first intersection along the incoming ray is always the facing surface.
 const bodies=meshes.filter(m=>m.isSkinnedMesh),bodyBounds=new T.Box3();
 for(const mesh of bodies.length?bodies:meshes)bodyBounds.union((mesh.isSkinnedMesh?mesh.boundingBox:mesh.geometry.boundingBox).clone().applyMatrix4(mesh.matrixWorld));
 const shield=m=>{for(let p=m;p;p=p.parent)if(p.userData.combatShieldSurface||p.userData.studioShield||/shield/i.test(p.name))return true;return false;};
 const targets=bodies.length?meshes.filter(m=>m.isSkinnedMesh||shield(m)):meshes;
 const center=bodyBounds.getCenter(new T.Vector3()),span=bounds.getSize(new T.Vector3()).length()+1;
 const side=new T.Vector3().crossVectors(direction,Math.abs(direction.y)>.95?new T.Vector3(1,0,0):new T.Vector3(0,1,0)).normalize(),up=new T.Vector3().crossVectors(side,direction).normalize();
 let loU=Infinity,hiU=-Infinity,loV=Infinity,hiV=-Infinity;
 for(const x of [bodyBounds.min.x,bodyBounds.max.x])for(const y of [bodyBounds.min.y,bodyBounds.max.y])for(const z of [bodyBounds.min.z,bodyBounds.max.z]){const p=new T.Vector3(x,y,z).sub(center),u=p.dot(side),v=p.dot(up);loU=Math.min(loU,u);hiU=Math.max(hiU,u);loV=Math.min(loV,v);hiV=Math.max(hiV,v);}
 for(let attempt=0;attempt<24;attempt++){
  const aim=center.clone().addScaledVector(side,loU+(hiU-loU)*random()).addScaledVector(up,loV+(hiV-loV)*random());
  ray.set(aim.addScaledVector(direction,-span),direction);const hit=ray.intersectObjects(targets,false)[0];if(hit)return hit;
 }
 const aim=visible?.point||center;ray.set(aim.clone().addScaledVector(direction,-span),direction);
 return ray.intersectObjects(targets,false)[0]||null;
}
