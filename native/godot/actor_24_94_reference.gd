extends "res://actor.gd"
var idle_reference:Dictionary={}
var reference_full_idle:=false
func _profiled_sample()->void:
	if turn_layer!=null:turn_layer.restore()
	if action_blend!=null:action_blend.restore()
	var assignment: Dictionary = definition.assignments[action_aliases.get(action,action)]
	var begin := float(assignment.start)
	var end := float(assignment.end)
	var span := maxf(end - begin, 0.0001)
	var time := clock * float(assignment.get("speed", 1.0))
	if assignment.get("mode","")=="pose":time=0.0
	time = fposmod(time, span) if assignment.get("loop", false) else minf(time, span)
	if action=="death" and not death_placement.is_empty():
		var progress:=smoothstep(0.0,1.0,time/span)
		# Finish relocation while the actor is falling, before the prone recovery tail.
		var relocation:=smoothstep(0.0,0.55,time/span)
		position=death_placement.start.lerp(death_placement.end,relocation)
		position.y=lerpf(death_placement.start.y,death_placement.end.y,progress)
		quaternion=Quaternion.IDENTITY.slerp(death_placement.get("tilt",Quaternion.IDENTITY),progress)*Quaternion(Vector3.UP,death_placement.yaw+death_placement.angle*relocation)
	model.position=model_base_position+global_basis.inverse()*Vector3.UP*death_lift*smoothstep(0.15,0.85,time/span) if action=="death" else model_base_position
	var quiet_idle:bool=not reference_full_idle and not workshop_preview and str(definition.combat.get("raceId",""))=="orc" and (action=="idle" or action.ends_with("-idle")) and assignment.get("mode","")!="pose"
	var idle_key:String=str(action_aliases.get(action,action))
	if quiet_idle and not idle_reference.has(idle_key):
		player.seek(begin,true)
		var rest:Array=[]
		for bone in skeleton.get_bone_count():rest.append([skeleton.get_bone_pose_position(bone),skeleton.get_bone_pose_rotation(bone),skeleton.get_bone_pose_scale(bone)])
		idle_reference[idle_key]=rest
	player.seek(begin + time, true)
	if quiet_idle:
		var rest:Array=idle_reference[idle_key]
		for bone in skeleton.get_bone_count():
			skeleton.set_bone_pose_position(bone,rest[bone][0].lerp(skeleton.get_bone_pose_position(bone),.5))
			skeleton.set_bone_pose_rotation(bone,rest[bone][1].slerp(skeleton.get_bone_pose_rotation(bone),.5))
			skeleton.set_bone_pose_scale(bone,rest[bone][2].lerp(skeleton.get_bone_pose_scale(bone),.5))
	if action_blend!=null:action_blend.apply()
	if turn_layer!=null:turn_layer.apply()
	skeleton.force_update_all_bone_transforms()
	for mount in equipment.values():
		mount.root.transform = model.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(mount.bone) * mount.fit

	for flail in flails:flail.sample()
	settled_death=action=="death" and not death_placement.is_empty() and time>=span

