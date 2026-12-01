import {createPreparedPoseCache} from './combat-prepared-pose.mjs';
import {captureWorkshopActorState} from './combat-workshop-actor-state.mjs';

// One frame clock and one pose per actor/input combination. Never share an
// actor's mutable pose with another actor, even when they share an asset rig.
export function framePoseInputKey(entity,seconds,viewYaw){
 return JSON.stringify([captureWorkshopActorState(entity),seconds,viewYaw,
  entity.walkPresentation?.yawOffset,entity.aimYawOffset,entity.poseName,
  entity.sizeCategory,entity.missileAmmoQuantity,entity.rangedAim?.angle,
  entity.rangedAim?.started,entity.rangedAim?.releaseAt]);
}
export function createFramePoseCoordinator({sample,now=()=>performance.now(),count=()=>{}}){
 const poses=createPreparedPoseCache(),inputs=new WeakMap();let lastEpoch,frameTime;
 return {use(entity,frame,width,epoch,key,seconds,consume){
  if(lastEpoch!==epoch){lastEpoch=epoch;frameTime=now();}
  const prior=inputs.get(entity);
  const prepare=()=>{
   const pose=sample(frame,entity,seconds,frameTime,width);
   poses.save(entity,frame,width,epoch,pose,seconds);inputs.set(entity,{key,epoch});
   count('unitFramePreparations');
   return poses.use(entity,frame,width,epoch,consume,seconds);
  };
  if(!prior||prior.key!==key||prior.epoch!==epoch)return prepare();
  return poses.use(entity,frame,width,epoch,pose=>{
   if(!pose)return prepare();
   count('unitFramePoseReuses');return consume(pose);
  },seconds);
 }};
}
