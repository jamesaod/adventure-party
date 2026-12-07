extends RefCounted
## Native local-bone layering; locomotion retains hips, spine and head.
var actor
var arms:Array[int]=[]
var hips:int=-1
func setup(value)->void:
 actor=value
 for i in actor.skeleton.get_bone_count():
  var n:String=actor.skeleton.get_bone_name(i).to_lower()
  if 'hip' in n or 'pelvis' in n:hips=i
  if 'arm' in n or 'hand' in n or 'shoulder' in n or 'finger' in n or 'thumb' in n or 'index' in n or 'middle' in n or 'ring' in n or 'pinky' in n:arms.append(i)
func length(key:String)->float:
 return actor.player.get_animation(actor.definition.movementLab[key]).length
func pose(key:String,time:float)->void:
 actor.player.play(actor.definition.movementLab[key])
 actor.player.seek(time,true)
func sample(key:String,time:float,natural:bool=true,cancel_yaw:bool=false)->void:
 actor.model.position=actor.model_base_position
 var phase:float=fposmod(time/maxf(length(key),0.001),1.0)
 pose('Hold',phase*length('Hold') if natural and key!='Idle' else 0.0)
 var rotations:Array[Quaternion]=[]
 for i in arms:rotations.append(actor.skeleton.get_bone_pose_rotation(i))
 pose(key,fposmod(time,maxf(length(key),0.001)))
 for j in arms.size():actor.skeleton.set_bone_pose_rotation(arms[j],rotations[j])
 if cancel_yaw and hips>=0:
  var e:Vector3=actor.skeleton.get_bone_pose_rotation(hips).get_euler();e.y=0
  actor.skeleton.set_bone_pose_rotation(hips,Quaternion.from_euler(e))
 actor.skeleton.force_update_all_bone_transforms()
 if hips>=0:
  var p:Vector3=actor.model.to_local(actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(hips).origin))
  actor.model.position.x=-p.x*actor.model.scale.x
  actor.model.position.z=-p.z*actor.model.scale.z
 for mount in actor.equipment.values():
  mount.root.transform=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(mount.bone)*mount.fit


