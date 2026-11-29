// Prepared, stateless death presentation. No per-frame integration or actor cache.
export function createFlailRelease(T,{model,group,visual,length,metresToWorld}){
 const parent=model.parent,position=model.position.clone(),quaternion=model.quaternion.clone(),scale=model.scale.clone();
 function restore(){if(model.parent!==parent)parent.add(model);model.position.copy(position);model.quaternion.copy(quaternion);model.scale.copy(scale);}
 function capture(){
  group.updateMatrixWorld(true);group.attach(model);
  const start={position:model.position.clone(),quaternion:model.quaternion.clone(),scale:model.scale.clone()};
  const direction=new T.Vector3(0,1,0).applyQuaternion(start.quaternion);direction.y=0;if(direction.lengthSq()<1e-8)direction.set(1,0,0);direction.normalize();
  const tip=group.worldToLocal(visual.tip());
  const startBall=tip.clone().add(new T.Vector3(0,-length*metresToWorld,0));
  const end={position:start.position.clone(),quaternion:new T.Quaternion().setFromUnitVectors(new T.Vector3(0,1,0),direction),scale:start.scale.clone()};
  end.position.y=.04*metresToWorld;
  model.position.copy(end.position);model.quaternion.copy(end.quaternion);group.updateMatrixWorld(true);
  const endBall=group.worldToLocal(visual.tip()).addScaledVector(direction,length*metresToWorld);endBall.y=.15*metresToWorld;
  visual.show(group.localToWorld(endBall.clone()));group.updateMatrixWorld(true);
  const bounds=new T.Box3().setFromObject(model).applyMatrix4(group.matrixWorld.clone().invert());
  const lift=.005*metresToWorld-bounds.min.y;end.position.y+=lift;endBall.y+=lift;
  restore();return {start,end,startBall,endBall};
 }
 function apply(record,t){
  const w=Math.max(0,Math.min(1,t)),ease=w*w*(3-2*w);
  if(model.parent!==group)group.add(model);
  model.position.lerpVectors(record.start.position,record.end.position,ease);
  model.quaternion.slerpQuaternions(record.start.quaternion,record.end.quaternion,ease);model.scale.copy(record.start.scale);
  group.updateMatrixWorld(true);visual.show(group.localToWorld(record.startBall.clone().lerp(record.endBall,ease)));
 }
 return {restore,capture,apply};
}
