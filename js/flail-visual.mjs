import {createFlailChainGeometry} from './flail-chain.mjs';
// Shared flail geometry pose: the chain and head are independent of the handle.
export function createFlailVisual(T,model){
 const head=model.getObjectByName('FlailHead'),chain=model.getObjectByName('FlailChain');if(!head||!chain)return null;
 chain.geometry.dispose();chain.geometry=createFlailChainGeometry(T,{length:.365});chain.scale.set(1,1,1);
 chain.material=new T.MeshStandardMaterial({color:0x69727a,metalness:.7,roughness:.55});
 const v=()=>new T.Vector3(),up=new T.Vector3(0,1,0),q=new T.Quaternion();
 const basePositions=chain.geometry.attributes.position.array.slice(),baseNormals=chain.geometry.attributes.normal.array.slice();let bent=false;
 function restoreChain(){if(!bent)return;chain.geometry.attributes.position.array.set(basePositions);chain.geometry.attributes.normal.array.set(baseNormals);chain.geometry.attributes.position.needsUpdate=true;chain.geometry.attributes.normal.needsUpdate=true;chain.geometry.computeBoundingSphere();bent=false;}
 function tip(){return model.localToWorld(new T.Vector3(0,.47,0));}
 function show(ballWorld){restoreChain();model.updateWorldMatrix(true,true);const a=tip(),dir=a.clone().sub(ballWorld).normalize(),scale=model.getWorldScale(v()).x,eye=ballWorld.clone().addScaledVector(dir,.135*Math.abs(scale));head.position.copy(head.parent.worldToLocal(ballWorld.clone()));head.quaternion.copy(head.parent.getWorldQuaternion(q).invert().multiply(new T.Quaternion().setFromUnitVectors(up,dir)));const middle=a.clone().add(eye).multiplyScalar(.5);chain.position.copy(chain.parent.worldToLocal(middle));chain.quaternion.copy(chain.parent.getWorldQuaternion(q).invert().multiply(new T.Quaternion().setFromUnitVectors(up,dir)));chain.scale.y=a.distanceTo(eye)/(.365*Math.abs(scale));}
 function showFlexible(ballWorld,{length,groundY=0}){
  show(ballWorld);chain.updateWorldMatrix(true,false);
  const a=tip(),axis=a.clone().sub(ballWorld).normalize(),eye=ballWorld.clone().addScaledVector(axis,.135*Math.abs(model.getWorldScale(v()).x));
  const span=a.distanceTo(eye),available=Math.max(span,length-.135*Math.abs(model.getWorldScale(v()).x));
  const sag=Math.min(available*.45,Math.sqrt(Math.max(0,available*available-span*span))*.5);
  if(sag<1e-6)return;
  const pos=chain.geometry.attributes.position,point=v();
  const inverse=chain.matrixWorld.clone().invert(),floor=groundY+.005*Math.abs(model.getWorldScale(v()).x);
  for(let i=0;i<pos.count;i++){point.fromArray(basePositions,i*3).applyMatrix4(chain.matrixWorld);const t=Math.max(0,Math.min(1,basePositions[i*3+1]/.365+.5));point.y=Math.max(floor,point.y-4*t*(1-t)*sag);point.applyMatrix4(inverse);pos.setXYZ(i,point.x,point.y,point.z);}
  pos.needsUpdate=true;chain.geometry.computeVertexNormals();chain.geometry.computeBoundingSphere();bent=true;
 }
 return {tip,show,showFlexible,restoreChain,rest(length=.5){const a=tip(),scale=Math.abs(model.getWorldScale(v()).x);show(a.add(new T.Vector3(0,-length*scale,0)));}};
}
