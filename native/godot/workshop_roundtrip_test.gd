extends SceneTree
func _initialize():call_deferred("run")
func run():
 var file:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--workshop-manifest="):file=arg.trim_prefix("--workshop-manifest=")
 assert(not file.is_empty())
 var loaded=preload("res://workshop_assets.gd").open_generation(file)
 assert(not loaded.is_empty(),"Runtime Workshop GLB load failed")
 var world:=Node3D.new();root.add_child(world)
 var camera:=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,2,4);camera.look_at(Vector3(0,0.8,0))
 world.add_child(preload("res://daylight.gd").new())
 var actor=preload("res://actor.gd").new();world.add_child(actor);actor.setup(loaded.scene,loaded.definition,0);actor.paused=true
 var maximum:=0.0;var equipment_error:=0.0
 for slot in actor.definition.assignments:
  var assignment:Dictionary=actor.definition.assignments[slot]
  actor.set_action(slot)
  actor.clock=(float(assignment.end)-float(assignment.start))*0.45/float(assignment.get("speed",1))
  actor.sample()
  for reference in actor.definition.references[slot]:
   var bone:int=actor.skeleton.find_bone(reference.name);assert(bone>=0)
   var actual:Vector3=actor.model.global_transform.affine_inverse()*actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone).origin
   var expected:=Vector3(reference.position[0],reference.position[1],reference.position[2])
   maximum=maxf(maximum,actual.distance_to(expected));assert(actual.distance_to(expected)<0.002,"Authored pose changed on runtime GLB import")
  for reference in actor.definition.equipmentReferences[slot]:
   var actual:Transform3D=actor.model.global_transform.affine_inverse()*actor.equipment[reference.slot].root.global_transform
   var expected:Transform3D=actor.matrix_from_array(reference.matrix)
   for point in [Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
    var error:float=(actual*point).distance_to(expected*point);equipment_error=maxf(error,equipment_error)
    assert(error<0.003,"Edited equipment fit changed on runtime import")
 var timing=preload("res://combat_timing.gd").attack(actor.definition.assignments.bow,"bow")
 assert(absf(timing.windup-(actor.definition.assignments.bow.bowTiming.release-actor.definition.assignments.bow.start)/actor.definition.assignments.bow.speed)<0.00001)
 actor.set_action("bow");actor.clock=timing.windup;actor.sample();assert(actor.projectile_release_point().is_finite())
 for weapon in actor.definition.weaponVariants:
  assert(actor.apply_weapon(weapon));actor.set_action(actor.attack_slot());actor.sample()
 await process_frame;await process_frame
 print("NATIVE_WORKSHOP_ACTOR_PASS pose_error=",maximum," equipment_error=",equipment_error," runtime GLB, edited timing, sockets, weapon actions")
 world.free();quit()
