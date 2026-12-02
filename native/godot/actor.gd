extends Node3D
## Actor owns its scene, skeleton, AnimationPlayer and action clock.
## Imported meshes/materials/Animation resources stay shared and immutable.
signal foot_planted(point:Vector3)
var foot_bones:Array[int]=[]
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
var model_base_y:=0.0
var model_base_position:=Vector3.ZERO
var ground_sampler: Callable
var grass_contact_bones: Array[int]=[]

static func matrix_from_array(values: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(values[0], values[1], values[2]), Vector3(values[4], values[5], values[6]), Vector3(values[8], values[9], values[10])), Vector3(values[12], values[13], values[14]))

func setup(scene: PackedScene, metadata: Dictionary, phase: float) -> void:
	definition = metadata.duplicate()
	model = scene.instantiate()
	add_child(model)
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
	var variants: Dictionary=metadata.get("weaponVariants",{})
	for key in variants:
		equipment_variants[key]=create_equipment(variants[key].equipment)
	active_weapon=str(metadata.combat.weapon.item)
	if equipment_variants.is_empty():equipment_variants[active_weapon]=create_equipment(metadata.equipment)
	equipment=equipment_variants[active_weapon]
	for key in equipment_variants:
		for mount in equipment_variants[key].values():mount.root.visible=key==active_weapon
	model_base_y=model.position.y;model_base_position=model.position
	# Prepare resting bounds once per imported appearance, never in the frame loop.
	var support_key:=scene.resource_path+JSON.stringify([metadata.height,factor,metadata.bindBounds,metadata.assignments.death])
	if not death_support_cache.has(support_key):
		set_action("death")
		var death: Dictionary=definition.assignments.death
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
	set_meta("death_support",death_support_cache[support_key].support)
	set_meta("death_geometry",death_support_cache[support_key].geometry)
	preload("res://projectile_hits.gd").warm(self)
	set_action("idle", phase)

func attack_slot() -> String:
	return str(definition.combat.get("actionSlots",{}).get("attack","one-handed-swing"))

func set_action(slot: String, phase: float = 0.0) -> void:
	assert(definition.assignments.has(slot) and player.has_animation(slot), "Missing assigned action " + slot)
	if slot=="death" and ground_sampler.is_valid():
		death_lift=-INF
		for point in get_meta("death_support",[]):
			var world: Vector3=global_transform*point
			death_lift=maxf(death_lift,float(ground_sampler.call(world.x,world.z))-world.y)
		if not is_finite(death_lift):death_lift=0.0
	if action=="move":walk_clock=clock
	settled_death=false
	action = slot
	clock = walk_clock if slot=="move" and phase==0.0 else phase
	player.play(str(action_aliases.get(slot,slot)))
	sample()

func sample() -> void:
	var assignment: Dictionary = definition.assignments[action_aliases.get(action,action)]
	var begin := float(assignment.start)
	var end := float(assignment.end)
	var span := maxf(end - begin, 0.0001)
	var time := clock * float(assignment.get("speed", 1.0))
	if action=="idle" or action.ends_with("-idle") or assignment.get("mode","")=="pose":time=0.0
	time = fposmod(time, span) if assignment.get("loop", false) else minf(time, span)
	if action=="death" and not death_placement.is_empty():
		var progress:=smoothstep(0.0,1.0,time/span)
		position=death_placement.start.lerp(death_placement.end,progress)
		quaternion=Quaternion.IDENTITY.slerp(death_placement.get("tilt",Quaternion.IDENTITY),progress)*Quaternion(Vector3.UP,death_placement.yaw+death_placement.angle*progress)
	model.position=model_base_position+global_basis.inverse()*Vector3.UP*death_lift*smoothstep(0.15,0.85,time/span) if action=="death" else model_base_position
	player.seek(begin + time, true)
	skeleton.force_update_all_bone_transforms()
	for mount in equipment.values():
		mount.root.transform = model.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(mount.bone) * mount.fit

	for flail in flails:flail.sample()
	settled_death=action=="death" and not death_placement.is_empty() and time>=span

func _process(delta: float) -> void:
	if not paused and not settled_death:
		clock += delta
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
	var contacts: Array=[]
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
		model.add_child(root)
		var equipment_scene: PackedScene = load("res://generated/" + descriptor.file)
		var visual: Node3D = equipment_scene.instantiate()
		root.add_child(visual)
		if descriptor.has("flail"):
			var flail=preload("res://flail_presentation.gd").new();flail.prepare(self,visual,descriptor);flails.append(flail)
		for hidden in descriptor.hidden:
			for node in visual.find_children(hidden, "Node3D", true, false): node.hide()
		for string_matrix in descriptor.restStrings:
			var line := MeshInstance3D.new()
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
		var bone := skeleton.find_bone(descriptor.bone)
		assert(bone >= 0, "Missing equipment socket " + descriptor.bone)
		mounts[descriptor.slot] = {"root": root, "bone": bone, "fit": matrix_from_array(descriptor.matrix)}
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
	action_aliases=variant.actions
	set_action("idle")
	return true

func sample_foot_plants() -> void:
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
