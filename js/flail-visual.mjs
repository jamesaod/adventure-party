import {createFlailChainGeometry} from './flail-chain.mjs';
// Shared flail geometry pose: the chain and head are independent of the handle.
export function createFlailVisual(T,model){
 const head=model.getObjectByName('FlailHead'),chain=model.getObjectByName('FlailChain');if(!head||!chain)return null;
 chain.geometry.dispose();chain.geometry=createFlailChainGeometry(T,{length:.365});chain.scale.set(1,1,1);
 chain.material=new T.MeshStandardMaterial({color:0x69727a,metalness:.7,roughness:.55});
 const v=()=>new T.Vector3(),up=new T.Vector3(0,1,0),q=new T.Quaternion();
 function tip(){return model.localToWorld(new T.Vector3(0,.47,0));}
 function show(ballWorld){model.updateWorldMatrix(true,true);const a=tip(),dir=a.clone().sub(ballWorld).normalize(),scale=model.getWorldScale(v()).x,eye=ballWorld.clone().addScaledVector(dir,.135*Math.abs(scale));head.position.copy(head.parent.worldToLocal(ballWorld.clone()));head.quaternion.copy(head.parent.getWorldQuaternion(q).invert().multiply(new T.Quaternion().setFromUnitVectors(up,dir)));const middle=a.clone().add(eye).multiplyScalar(.5);chain.position.copy(chain.parent.worldToLocal(middle));chain.quaternion.copy(chain.parent.getWorldQuaternion(q).invert().multiply(new T.Quaternion().setFromUnitVectors(up,dir)));chain.scale.y=a.distanceTo(eye)/(.365*Math.abs(scale));}
 return {tip,show,rest(length=.5){const a=tip(),scale=Math.abs(model.getWorldScale(v()).x);show(a.add(new T.Vector3(0,-length*scale,0)));}};
}
