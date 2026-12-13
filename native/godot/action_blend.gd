extends RefCounted
const IDLE_DURATION:=.20
# Snapshot-to-live-pose blend: one animation evaluation, independent action clock.
var actor
var source:Array=[]
var unblended:Array=[]
var elapsed:=0.0
var duration:=0.0
func setup(value):actor=value
func pose()->Array:
 var result:Array=[]
 for bone in actor.skeleton.get_bone_count():
  result.append([actor.skeleton.get_bone_pose_position(bone),actor.skeleton.get_bone_pose_rotation(bone),actor.skeleton.get_bone_pose_scale(bone)])
 return result
func write(values:Array)->void:
 for bone in values.size():
  actor.skeleton.set_bone_pose_position(bone,values[bone][0])
  actor.skeleton.set_bone_pose_rotation(bone,values[bone][1])
  actor.skeleton.set_bone_pose_scale(bone,values[bone][2])
func restore()->void:
 if not unblended.is_empty():write(unblended);unblended.clear()
func begin(slot:String)->void:
 # Current displayed pose is the source, including interrupted transitions.
 if actor.turn_layer!=null:actor.turn_layer.restore()
 var old:String=actor.action
 if old==slot or slot=="death" or old=="death":
  restore();source.clear();return
 source=pose();elapsed=0.
 duration=.18 if actor.definition.get("reactionVariants",{}).values().any(func(keys):return slot in keys) else .16 if slot=="move" or slot.ends_with("-move") else (IDLE_DURATION if slot=="idle" or slot.ends_with("-idle") else .10)
func apply()->void:
 if source.is_empty():return
 if elapsed>=duration:source.clear();return
 unblended=pose()
 var weight:float=smoothstep(0.,duration,elapsed)
 for bone in source.size():
  actor.skeleton.set_bone_pose_position(bone,source[bone][0].lerp(unblended[bone][0],weight))
  actor.skeleton.set_bone_pose_rotation(bone,source[bone][1].slerp(unblended[bone][1],weight))
  actor.skeleton.set_bone_pose_scale(bone,source[bone][2].lerp(unblended[bone][2],weight))
