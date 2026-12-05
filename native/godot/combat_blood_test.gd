extends SceneTree
class Actor extends Node3D:
 var skeleton:Skeleton3D
 var snow_body_shapes:Dictionary={}
class Field extends Node3D:
 var controller={"field":{"radius":100,"blocked":{}}}
 var camera:Camera3D
func _initialize():call_deferred("run")
func run():
 var field=Field.new();root.add_child(field)
 var actor=Actor.new();field.add_child(actor)
 actor.skeleton=Skeleton3D.new();actor.add_child(actor.skeleton)
 actor.skeleton.add_bone("Spine");actor.skeleton.set_bone_pose_position(0,Vector3(0,1,0))
 var blood=load("res://combat_blood.gd").new();field.add_child(blood);blood.view=field;blood.rng.seed=42
 var point=Vector3(0,1,0.1)
 blood.emit_burst(actor,false,{"bone":0,"point":point},Vector3.FORWARD)
 var burst=blood.bursts[0]
 assert(blood.anchor_position(burst).distance_to(point)<0.0001)
 for drop in burst.drops:
  assert((drop.end-point).normalized().dot(Vector3.FORWARD)>=cos(deg_to_rad(10.01)))
 blood.release_drops(burst)
 var released:Vector3=blood.drop_position(burst,burst.drops[0])
 actor.skeleton.set_bone_pose_position(0,Vector3(0,0.2,0))
 assert(blood.drop_position(burst,burst.drops[0]).distance_to(released)<.0001,"Airborne drops followed the body")
 assert(absf(blood.anchor_position(burst).y-0.2)<0.0001)
 actor.position.x=2
 assert(absf(blood.anchor_position(burst).x-2)<0.0001)
 blood.emit_burst(actor,true)
 assert(blood.bursts[-1].bone==0)
 assert(blood.bursts[-1].local_origin.distance_to(burst.local_origin)<.0001,"Death lost the original wound")
 actor.skeleton.set_bone_pose_position(0,Vector3(0,0.1,0))
 assert(absf(blood.anchor_position(blood.bursts[-1]).y-0.1)<0.0001)
 var falling=blood.bursts[-1]
 blood.release_drops(falling)
 var first:Vector3=falling.drops[0].released
 actor.position.x+=1.;falling.age=falling.drops[1].delay;blood.release_drops(falling)
 assert(falling.drops[0].released==first)
 assert(falling.drops[1].released.distance_to(blood.anchor_position(falling))<.0001,"Delayed emission missed moving wound")
 actor.snow_body_shapes={0:{"lo":Vector3(-.2,-.2,-.2),"hi":Vector3(.2,.2,.2)}}
 var center:Vector3=(actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(0)).origin
 assert(blood.surface_origin(actor,center,Vector3.RIGHT).distance_to(center+Vector3.RIGHT*.22)<.0001,"Spray starts inside the body")
 var outside:Vector3=center+Vector3.UP
 assert(blood.surface_origin(actor,outside,Vector3.RIGHT)==outside,"Unrelated body box moved the wound")
 actor.hide();var count=blood.bursts.size();blood.emit_burst(actor,false)
 assert(blood.bursts.size()==count)
 actor.show();blood._process(10);assert(blood.bursts.is_empty())
 assert(load("res://hex_battlefield.gd")!=null)
 print("PASS blood: impact origin, 10-degree cone, animated bone fall, corpse translation, death attachment, visibility, expiry")
 field.free();quit()
