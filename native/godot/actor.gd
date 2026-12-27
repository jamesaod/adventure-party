extends Node3D
var reaction_followup:=""
var reaction_duration_override:=-1.0
var reaction_auto_idle:=false
var reaction_defense:=""
var reaction_choices:Dictionary={}
var reaction_random:=RandomNumberGenerator.new()
var action_blend
var turn_layer
var workshop_preview:=false
## Actor owns its scene, skeleton, AnimationPlayer and action clock.
## Imported meshes/materials/Animation resources stay shared and immutable.
signal foot_planted(point:Vector3)
var foot_bones:Array[int]=[]
var snow_foot_shapes:Dictionary={}
var snow_body_shapes:Dictionary={}
var foot_contacts:Dictionary={}
var foot_sole:=INF
var embedded_arrows: Array[Node3D]=[]
var model: Node3D
var player: AnimationPlayer
var skeleton: Skeleton3D
var definition: Dictionary
var action := "idle"
var clock := 0.0
var walk_clock := 0.0
var gait_phase:=0.0
var gait_started:=false
var paused := false
var equipment: Dictionary = {}
var flails:Array=[]
var equipment_variants: Dictionary={}
var active_weapon := ""
var action_aliases: Dictionary={}
static var death_support_cache: Dictionary={}
var death_lift:=0.0
var death_placement:Dictionary={}
var settled_death:=false
var death_supports:Dictionary={}
var selected_death_slot:=""
var preparing_death_support:=false
var death_random:Callable

var model_base_y:=0.0
var model_base_position:=Vector3.ZERO
var ground_sampler: Callable
var grass_contact_bones: Array[int]=[]

static func matrix_from_array(values: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(values[0], values[1], values[2]), Vector3(values[4], values[5], values[6]), Vector3(values[8], values[9], values[10])), Vector3(values[12], values[13], values[14]))

func get_transform_to_body(body:Node3D)->Transform3D:
	var result:=Transform3D.IDENTITY
	while body!=self:
		result=body.transform*result
		body=body.get_parent_node_3d()
	return result

func setup(scene: PackedScene, metadata: Dictionary, phase: float, preview_only: bool = false) -> void:
	reaction_random.randomize()
	gait_phase=fposmod(phase,1.0)
	definition = metadata.duplicate()
	definition.assignments=metadata.assignments.duplicate()
	model = scene.instantiate()
	add_child(model)
	preload("res://workshop_appearance.gd").apply(model,metadata.get("modelAppearance",{}),not preview_only)
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for bone in skeleton.get_bone_count():
		var bone_name:=skeleton.get_bone_name(bone).to_lower()
		if "foot" in bone_name:foot_bones.append(bone)
		if "foot" in bone_name or "toe" in bone_name or "hand" in bone_name or "hips" in bone_name or "spine" in bone_name:
			grass_contact_bones.append(bone)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Calibrate from production skinned bind bounds, not an unskinned import AABB.
	var factor: float = float(metadata.height) * preload("res://render_scale.gd").AUTHORED_TO_WORLD / float(metadata.bindBounds.size[1])
	model.scale = Vector3.ONE * factor
	model.position.y = -float(metadata.bindBounds.min[1]) * factor
	# Skinning can expand the imported rest mesh by the rig's unit conversion.
	# Cover lunges and prone poses in actor space, before attaching equipment.
	if not preview_only:
		var reach:=float(metadata.height)*preload("res://render_scale.gd").AUTHORED_TO_WORLD*1.5
		var envelope:=AABB(Vector3(-reach,-reach*0.35,-reach),Vector3(2.0,1.85,2.0)*reach)
		for body in model.find_children("*","MeshInstance3D",true,false):
			if body.skin!=null:
				body.custom_aabb=get_transform_to_body(body).affine_inverse()*envelope
	var variants: Dictionary=metadata.get("weaponVariants",{})
	for key in variants:
		equipment_variants[key]=create_equipment(variants[key].equipment)
	active_weapon=str(metadata.combat.weapon.item)
	if equipment_variants.is_empty():equipment_variants[active_weapon]=create_equipment(metadata.equipment)
	equipment=equipment_variants[active_weapon]
	for key in equipment_variants:
		for mount in equipment_variants[key].values():mount.root.visible=key==active_weapon
	model_base_y=model.position.y;model_base_position=model.position
	if preview_only:
		workshop_preview=true
		paused=true
		set_action("idle",phase)
		return
	# Each authored fall has its own cached final geometry and support points.
	var support_key:=scene.resource_path+JSON.stringify([metadata.height,factor,metadata.bindBounds])
	preparing_death_support=true
	for slot in definition.get("deathVariants",["death"]):
		prepare_death_support(support_key+JSON.stringify(definition.assignments[slot]),str(slot))
	preparing_death_support=false
	action_aliases.erase("death")
	set_meta("death_support",death_supports.values()[0].support)
	set_meta("death_geometry",death_supports.values()[0].geometry)
	preload("res://projectile_hits.gd").warm(self)
	set_action("idle", phase)
	snow_foot_shapes=preload("res://snow_foot_shape.gd").prepare(self,support_key)
	snow_body_shapes=preload("res://snow_body_shape.gd").prepare(self,support_key)
	turn_layer=preload("res://turn_leg_layer.gd").new();turn_layer.setup(self)
	action_blend=preload("res://action_blend.gd").new();action_blend.setup(self)

func prepare_death_support(support_key:String,slot:String)->void:
	action_aliases["death"]=slot
	if not death_support_cache.has(support_key):
		set_action("death")
		var death: Dictionary=definition.assignments[slot]
		clock=(float(death.end)-float(death.start))/maxf(0.01,float(death.get("speed",1)))
		sample()
		var support: Array[Vector3]=[]
		var geometry: Array=[]
		var byte_count:=0
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			if mesh.skin==null:continue
			var palette: Array[Transform3D]=[]
			for bind in mesh.skin.get_bind_count():
				var bone: int=mesh.skin.get_bind_bone(bind)
				if bone<0:bone=skeleton.find_bone(mesh.skin.get_bind_name(bind))
				assert(bone>=0)
				palette.append(skeleton.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(bind))
			var transform_to_actor: Transform3D=global_transform.affine_inverse()*skeleton.global_transform
			for surface in mesh.mesh.get_surface_count():
				var arrays: Array=mesh.mesh.surface_get_arrays(surface)
				var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var bones: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
				var bins: Dictionary={}
				var rested:=PackedVector3Array();rested.resize(points.size())
				var influences:=bones.size()/points.size()
				for vertex in points.size():
					var posed:=Vector3.ZERO
					for influence in int(influences):
						var index:=vertex*int(influences)+influence
						posed+=(palette[bones[index]]*points[vertex])*weights[index]
					var local: Vector3=transform_to_actor*posed
					rested[vertex]=local
					var bin:=Vector2i(floori(local.x*8),floori(local.z*8))
					if not bins.has(bin) or local.y<bins[bin].y:bins[bin]=local
				support.append_array(bins.values())
				var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				geometry.append({"vertices":rested,"indices":indices})
				byte_count+=rested.size()*12+indices.size()*4
		var cached_bytes:=byte_count
		for record in death_support_cache.values():cached_bytes+=int(record.bytes)
		while not death_support_cache.is_empty() and (death_support_cache.size()>=64 or cached_bytes>16777216):
			var first=death_support_cache.keys()[0];cached_bytes-=int(death_support_cache[first].bytes);death_support_cache.erase(first)
		death_support_cache[support_key]={"support":support,"geometry":geometry,"bytes":byte_count}
	death_supports[slot]=death_support_cache[support_key]

# Called once per new fall; keep the choice through every sample/shadow/outline.
func choose_death_variant(roll:float)->void:
	var choices:Array=definition.get("deathVariants",["death"])
	var index:=clampi(int(floor(roll*choices.size())),0,choices.size()-1)
	selected_death_slot=str(choices[index])
	action_aliases["death"]=selected_death_slot
	definition.assignments.death=definition.assignments[selected_death_slot]
	set_meta("death_support",death_supports[selected_death_slot].support)
	set_meta("death_geometry",death_supports[selected_death_slot].geometry)

func attack_slot() -> String:
	return str(definition.combat.get("actionSlots",{}).get("attack","one-handed-swing"))

func set_action(slot: String, phase: float = 0.0) -> void:
	reaction_auto_idle=false;reaction_followup="";reaction_duration_override=-1.0
	if action_blend!=null:action_blend.begin(slot)
	if turn_layer!=null and slot in ["move","death"]:turn_layer.cancel()
	assert(definition.assignments.has(slot) and player.has_animation(slot), "Missing assigned action " + slot)
	if not preparing_death_support and not workshop_preview:
		if slot=="death" and (action!="death" or selected_death_slot.is_empty()):
			choose_death_variant(float(death_random.call()) if death_random.is_valid() else randf())
		elif slot!="death":selected_death_slot=""
	if slot=="death" and ground_sampler.is_valid():
		death_lift=-INF
		for point in get_meta("death_support",[]):
			var world: Vector3=global_transform*point
			death_lift=maxf(death_lift,float(ground_sampler.call(world.x,world.z))-world.y)
		if not is_finite(death_lift):death_lift=0.0
	if action=="move":walk_clock=clock
	if slot=="move" and not gait_started and not workshop_preview:
		var gait:Dictionary=definition.assignments[action_aliases.get(slot,slot)]
		walk_clock=gait_phase*maxf(0.0001,float(gait.end)-float(gait.start))/maxf(0.0001,float(gait.get("speed",1.0)))
		gait_started=true
	settled_death=false
	action = slot
	clock = walk_clock if slot=="move" and phase==0.0 else phase
	player.play(str(action_aliases.get(slot,slot)))
	sample()

func sample() -> void:
	var stamp:int=preload("res://combat_profiler.gd").start()
	_profiled_sample()
	preload("res://combat_profiler.gd").finish("Models / pose + equipment",stamp)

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
	var profile_details:bool=preload("res://combat_profiler.gd").enabled
	var pose_stamp:int=Time.get_ticks_usec() if profile_details else 0
	player.seek(begin + time, true)
	if profile_details:preload("res://combat_profiler.gd").finish("Models / animation seek",pose_stamp)
	pose_stamp=Time.get_ticks_usec() if profile_details else 0
	if action_blend!=null:action_blend.apply()
	if turn_layer!=null:turn_layer.apply()
	if profile_details:preload("res://combat_profiler.gd").finish("Models / action + turn blends",pose_stamp)
	pose_stamp=Time.get_ticks_usec() if profile_details else 0
	skeleton.force_update_all_bone_transforms()
	if profile_details:preload("res://combat_profiler.gd").finish("Models / bone transforms",pose_stamp)
	pose_stamp=Time.get_ticks_usec() if profile_details else 0
	if not equipment.is_empty():
		var skeleton_to_model:Transform3D=model.global_transform.affine_inverse()*skeleton.global_transform
		for mount in equipment.values():
			mount.root.transform = skeleton_to_model * skeleton.get_bone_global_pose(mount.bone) * mount.fit

	if profile_details:preload("res://combat_profiler.gd").finish("Models / equipment mounts",pose_stamp)
	pose_stamp=Time.get_ticks_usec() if profile_details else 0
	for flail in flails:flail.sample()
	if profile_details:preload("res://combat_profiler.gd").finish("Models / flail presentation",pose_stamp)
	settled_death=action=="death" and not death_placement.is_empty() and time>=span

func _process(delta: float) -> void:
	if not paused and not settled_death:
		clock += delta
		if reaction_auto_idle:
			var reaction:Dictionary=definition.assignments[action]
			var duration:float=reaction_duration_override if reaction_duration_override>=0 else (float(reaction.end)-float(reaction.start))/maxf(.01,float(reaction.get("speed",1)))
			if clock>=duration:
				var followup:String=reaction_followup
				set_action(followup if not followup.is_empty() else "idle")
				if not followup.is_empty():reaction_auto_idle=true;reaction_duration_override=.5
		if action_blend!=null:action_blend.elapsed+=delta
		sample()
		sample_foot_plants()

func pose_signature() -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in skeleton.get_bone_count():
		var transform := skeleton.get_bone_global_pose(i)
		for column in [transform.basis.x, transform.basis.y, transform.basis.z, transform.origin]:
			result.append_array([column.x, column.y, column.z])
	return result

# Reuse the current animated skeleton; no second animation evaluation or mesh scan.
func grass_contacts() -> Array:
	var stamp:int=preload("res://combat_profiler.gd").start()
	var result:Array=_profiled_grass_contacts()
	preload("res://combat_profiler.gd").finish("Actors / contact shapes",stamp)
	return result

func _profiled_grass_contacts()->Array:
	if not snow_body_shapes.is_empty() and (action=="death" or "prone" in action):return preload("res://grass_shape_contacts.gd").build(self)+preload("res://grass_shape_contacts.gd").equipment(self)
	if not snow_foot_shapes.is_empty() and action!="death" and not "prone" in action:return preload("res://grass_shape_contacts.gd").build(self)+preload("res://grass_shape_contacts.gd").equipment(self)
	var contacts: Array=preload("res://grass_shape_contacts.gd").equipment(self)
	if not is_instance_valid(skeleton):return contacts
	for bone in grass_contact_bones:
		var bone_name:=skeleton.get_bone_name(bone).to_lower()
		var foot: bool="foot" in bone_name or "toe" in bone_name
		if not foot and action!="death":continue
		var point: Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		var ground: float=ground_sampler.call(point.x,point.z) if ground_sampler.is_valid() else global_position.y
		var unit_scale: float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
		var gap:=maxf(0.0,(point.y-ground)/unit_scale-(0.10 if foot else 0.06))
		var strength:=1.0-smoothstep(0.02,0.18,gap)
		if strength>0.01:contacts.append(Vector4(point.x,point.z,(0.18 if foot else 0.25)*unit_scale,strength))
	return contacts

func projectile_release_point() -> Vector3:
	for descriptor in definition.equipment:
		if descriptor.has("projectileSocket"):
			var socket: Dictionary=descriptor.projectileSocket
			var bone:=skeleton.find_bone(socket.bone)
			assert(bone>=0,"Missing Workshop projectile socket bone")
			return skeleton.global_transform*skeleton.get_bone_global_pose(bone)*Vector3(socket.position[0],socket.position[1],socket.position[2])
	return global_position+Vector3.UP*float(definition.height)*0.75*preload("res://render_scale.gd").AUTHORED_TO_WORLD

func create_equipment(descriptors: Array) -> Dictionary:
	var mounts: Dictionary={}
	for descriptor in descriptors:
		var root := Node3D.new()
		root.name = "Equipment_" + descriptor.slot
		root.set_meta("workshop_equipment",true)
		model.add_child(root)
		var equipment_scene:PackedScene
		if definition.has("asset_root"):
			equipment_scene=preload("res://workshop_assets.gd").load_scene(str(definition.asset_root)+str(descriptor.file),str(descriptor.generatedSha256))
		else:equipment_scene=load(str(definition.get("equipment_root","res://generated/")).path_join(descriptor.file))
		assert(equipment_scene!=null,"Workshop equipment failed to load: "+str(descriptor.file))
		var visual: Node3D = equipment_scene.instantiate()
		root.add_child(visual)
		if descriptor.has("flail"):
			var flail=preload("res://flail_presentation.gd").new();flail.prepare(self,visual,descriptor);flails.append(flail)
		for hidden in descriptor.hidden:
			for node in visual.find_children(hidden, "Node3D", true, false): node.hide()
		for string_matrix in descriptor.restStrings:
			var line := MeshInstance3D.new()
			line.name="NativeBowRestString"
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.0018
			cylinder.bottom_radius = 0.0018
			cylinder.height = 1.0
			cylinder.radial_segments = 6
			line.mesh = cylinder
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("d8c49d")
			material.roughness = 1.0
			line.material_override = material
			root.add_child(line)
			line.transform = matrix_from_array(string_matrix)
		root.set_meta("grass_parts",preload("res://grass_shape_contacts.gd").prepare_equipment(root))
		var bone := skeleton.find_bone(descriptor.bone)
		assert(bone >= 0, "Missing equipment socket " + descriptor.bone)
		mounts[descriptor.slot] = {"root": root, "bone": bone, "fit": matrix_from_array(descriptor.matrix),"contact":matrix_from_array(descriptor.contactMatrix) if descriptor.has("contactMatrix") else Transform3D.IDENTITY}
	return mounts

func apply_weapon(item: String) -> bool:
	if not equipment_variants.has(item):return false
	var variant: Dictionary=definition.get("weaponVariants",{}).get(item,{})
	if variant.is_empty():return false
	for mount in equipment.values():mount.root.hide()
	equipment=equipment_variants[item]
	for mount in equipment.values():mount.root.show()
	active_weapon=item
	definition.combat=variant.combat
	definition.equipment=variant.equipment
	action_aliases=variant.actions.duplicate()
	set_action("idle")
	return true

func sample_foot_plants() -> void:
	var stamp:int=preload("res://combat_profiler.gd").start()
	_profiled_sample_foot_plants()
	preload("res://combat_profiler.gd").finish("Actors / foot plants",stamp)

func _profiled_sample_foot_plants()->void:
	if action!="move":foot_contacts.clear();return
	var factor:float=float(definition.bindBounds.size[1])/float(definition.height)
	for bone in foot_bones:
		var p:Vector3=model.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		foot_sole=minf(foot_sole,p.y)
	for bone in foot_bones:
		var world:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		var p:Vector3=model.global_transform.affine_inverse()*world
		var clearance:=maxf(0,(p.y-foot_sole)/factor)
		var old:Dictionary=foot_contacts.get(bone,{})
		var raised:bool=old.get("raised",false) or clearance>0.05
		if not old.is_empty() and clock>old.clock and clock-old.clock<=0.2 and raised and clearance<=0.025:
			raised=false;foot_planted.emit(world)
		foot_contacts[bone]={"clock":clock,"raised":raised}

# Preserve foot calibration even when the empty snow field skips brush generation.
func calibrate_snow_feet()->void:
	if not is_instance_valid(skeleton) or action=="death" or "prone" in action:return
	var inverse:Transform3D=model.global_transform.affine_inverse()*skeleton.global_transform
	for bone in foot_bones:
		foot_sole=minf(foot_sole,(inverse*skeleton.get_bone_global_pose(bone).origin).y)

# Snow uses foot-only contacts and physical clearance, never grass pressure disks.
func snow_contacts()->Array:
	var result:Array=[]
	if not is_instance_valid(skeleton):return result
	result.append_array(preload("res://snow_body_shape.gd").contacts(self))
	if action=="death" or "prone" in action:return result
	var factor:float=float(definition.bindBounds.size[1])/float(definition.height)
	for bone in foot_bones:
		var local:Vector3=model.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		foot_sole=minf(foot_sole,local.y)
	for bone in foot_bones:
		var world:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		var local:Vector3=model.global_transform.affine_inverse()*world
		var angle:=rotation.y
		var children:=skeleton.get_bone_children(bone)
		if not children.is_empty():
			var toe:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(children[0]).origin
			var direction:=Vector2(toe.x-world.x,toe.z-world.z)
			if direction.length()>0.001:angle=atan2(direction.y,direction.x)
		var scale:float=preload("res://render_scale.gd").AUTHORED_TO_WORLD
		var length:=0.27*scale;var width:=0.11*scale;var clearance:=maxf(0,(local.y-foot_sole)/factor)
		var corners:PackedVector3Array=snow_foot_shapes.get(bone,PackedVector3Array())
		if not corners.is_empty():
			var lo:=Vector2(INF,INF);var hi:=-lo;var sole:=INF;var c:=cos(angle);var sn:=sin(angle)
			for corner in corners:
				var p:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(bone)*corner
				var q:=Vector2(p.x*c+p.z*sn,-p.x*sn+p.z*c);lo=lo.min(q);hi=hi.max(q);sole=minf(sole,p.y)
			var middle:=(lo+hi)*0.5;world.x=middle.x*c-middle.y*sn;world.z=middle.x*sn+middle.y*c
			length=maxf(0.001,hi.x-lo.x);width=maxf(0.001,hi.y-lo.y)
			# Original calibrated foot-joint clearance; projected bounds only set the brush shape.
		result.append({"id":str(get_instance_id())+":"+str(bone),"x":world.x,"z":world.z,"angle":angle,"length":length,"width":width,"clearance":clearance,"time":Time.get_ticks_usec()/1000000.0})
	return result
