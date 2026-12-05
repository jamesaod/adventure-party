extends Node3D
const Actor = preload("res://actor.gd")
var actors: Array = []
var camera: Camera3D
var label: Label
var yaw := 0.0
var age := 0.0
var self_test := false
var manifest: Dictionary

func _ready() -> void:
	self_test = "--self-test" in OS.get_cmdline_user_args()
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
	add_child(preload("res://daylight.gd").new())
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(16, 12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("53614a")
	mat.roughness = 1.0
	ground.material_override = mat
	add_child(ground)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	add_child(camera)
	update_camera()
	for i in manifest.units.size():
		var metadata: Dictionary = manifest.units[i]
		var scene: PackedScene = load("res://generated/" + metadata.id + ".glb")
		for j in 2:
			var actor := Actor.new()
			actor.name = metadata.id + "_" + str(j)
			add_child(actor)
			actor.setup(scene, metadata, j * 0.37)
			actor.position = Vector3((i * 2 + j - 1.5) * 2.0, 0, 0)
			actors.append(actor)
	label = Label.new()
	label.position = Vector2(18, 18)
	label.add_theme_font_size_override("font_size", 18)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(label)
	print("G002: production bodies and rigid equipment loaded; ", RenderingServer.get_current_rendering_method())
	if self_test:
		call_deferred("run_tests")

func update_camera() -> void:
	camera.position = Vector3(sin(yaw) * 12, 9, cos(yaw) * 12)
	camera.look_at(Vector3(0, 0.8, 0))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_1: set_all("idle")
		KEY_2: set_all("move")
		KEY_3: set_all("one-handed-swing")
		KEY_4: actors[0].set_action("death")
		KEY_5: actors[2].set_action("death")
		KEY_SPACE:
			for actor in actors: actor.paused = not actor.paused
		KEY_Q:
			yaw -= PI / 3.0
			update_camera()
		KEY_E:
			yaw += PI / 3.0
			update_camera()
		KEY_ESCAPE: get_tree().quit()

func set_all(slot: String) -> void:
	for i in actors.size(): actors[i].set_action(slot, i * 0.17)

func _process(delta: float) -> void:
	age += delta
	if label:
		label.text = "ADVENTURE PARTY / GODOT G002 — body and rigid equipment import\nBow draw/arrow sequencing, combat and battlefield effects still pending\n1 Idle   2 Move   3 Attack   4 Elf A death   5 Orc A death   Space Pause   Q/E View\nFPS %d | Draws %d | Primitives %d | Video memory estimate %.1f MiB" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0]

func run_tests() -> void:
	var checks: Array = []
	var max_pose_error := 0.0
	var max_equipment_error := 0.0
	for actor in actors: actor.paused = true
	for offset in [0, 2]:
		var a = actors[offset]
		var b = actors[offset + 1]
		assert(a.skeleton != b.skeleton and a.player != b.player)
		var ma = a.model.find_children("*", "MeshInstance3D", true, false)[0]
		var mb = b.model.find_children("*", "MeshInstance3D", true, false)[0]
		assert(ma.mesh == mb.mesh, "Immutable body mesh should be shared")
		assert(a.player.get_animation("move") == b.player.get_animation("move"), "Immutable animation resource should be shared")
		for slot in a.equipment:
			assert(a.equipment[slot].root != b.equipment[slot].root, "Equipment nodes must be private")
			var equipment_a = a.equipment[slot].root.find_children("*", "MeshInstance3D", true, false)[0]
			var equipment_b = b.equipment[slot].root.find_children("*", "MeshInstance3D", true, false)[0]
			assert(equipment_a.mesh == equipment_b.mesh, "Immutable equipment geometry should be shared")
		a.set_action("move", 0.1)
		b.set_action("move", 0.4)
		var before = b.pose_signature()
		var neighbor_mount: Transform3D = b.equipment.main.root.transform
		assert(a.pose_signature() != before, "Independent animation phases must differ")
		a.set_action("death", 0.6)
		assert(b.pose_signature() == before, "Another actor's death changed this skeleton")
		assert(b.equipment.main.root.transform == neighbor_mount, "Another actor's death changed this equipment")
		for slot in a.definition.assignments:
			a.set_action(slot, 0.0)
			var start = a.pose_signature()
			var assignment: Dictionary = a.definition.assignments[slot]
			a.clock = (float(assignment.end) - float(assignment.start)) * 0.45 / float(assignment.get("speed", 1.0))
			a.sample()
			if slot=="idle" or slot.ends_with("-idle") or assignment.get("mode","")=="pose":assert(start==a.pose_signature(),"Authored held pose changed")
			else:assert(start != a.pose_signature(), "Animation is static: " + slot)
			for reference in a.definition.references[slot]:
				var bone: int = a.skeleton.find_bone(reference.name)
				assert(bone >= 0, "Missing reference bone " + reference.name)
				var actual: Vector3 = a.model.global_transform.affine_inverse() * a.skeleton.global_transform * a.skeleton.get_bone_global_pose(bone).origin
				var expected := Vector3(reference.position[0], reference.position[1], reference.position[2])
				max_pose_error = maxf(max_pose_error, actual.distance_to(expected))
				assert(actual.distance_to(expected) < 0.002, "Pose parity failed " + str(a.definition.id) + " / " + slot + " / " + str(reference.name) + " distance " + str(actual.distance_to(expected)))
			for reference in a.definition.equipmentReferences[slot]:
				var actual: Transform3D = a.model.global_transform.affine_inverse() * a.equipment[reference.slot].root.global_transform
				var expected: Transform3D = Actor.matrix_from_array(reference.matrix)
				for point in [Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
					var error: float = (actual * point).distance_to(expected * point)
					max_equipment_error = maxf(max_equipment_error, error)
					assert(error < 0.003, "Equipment fit parity failed " + str(a.definition.id) + " / " + slot + " / " + str(reference.slot) + " error " + str(error))
		checks.append({"unit": a.definition.id, "independentSkeleton": true, "sharedMesh": true, "sharedClips": true, "independentDeath": true, "assignedClipsAnimate": true})
	set_all("idle")
	for i in 5: await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) > 0, "No native draw submissions")
		get_viewport().get_texture().get_image().save_png("user://import-gate-frame.png")
	var report := {"build": "G002", "engine": Engine.get_version_info().string, "renderer": RenderingServer.get_current_rendering_method(), "poseLandmarks": 60, "maxPoseErrorSourceUnits": max_pose_error, "maxEquipmentErrorSourceUnits": max_equipment_error, "drawCalls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "checks": checks}
	var log := FileAccess.open("user://import-gate-results.json", FileAccess.WRITE)
	log.store_string(JSON.stringify(report, "\t"))
	print("IMPORT_GATE_PASS ", JSON.stringify(report))
	get_tree().quit()
