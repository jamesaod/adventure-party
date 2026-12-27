extends Node3D
## Disposable presentation adapter. Does not resolve movement, AI or combat rules.
const Actor = preload("res://actor.gd")
var actors: Array = []
var ready_for_test := false

func prepare(session: Dictionary, catalog: Dictionary) -> void:
	add_child(preload("res://daylight.gd").new())
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	floor.mesh.size = Vector2(40, 28)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("53614a")
	floor.material_override = material
	add_child(floor)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.0 if session.units.size() <= 12 else 27.0
	add_child(camera)
	camera.position = Vector3(0, 18, 22)
	camera.look_at(Vector3.ZERO)
	var scenes := {}
	var random := RandomNumberGenerator.new()
	random.seed = session.config.seed
	for unit in session.units:
		if not scenes.has(unit.definition_id): scenes[unit.definition_id] = preload("res://workshop_assets.gd").load_scene(str(catalog[unit.definition_id].asset_root).path_join(unit.definition_id+".glb"),catalog[unit.definition_id].get("generatedSha256","")) if catalog[unit.definition_id].has("asset_root") else load(catalog[unit.definition_id].get("combat_scene","res://generated/" + unit.definition_id + ".glb"))
		var actor := Actor.new()
		actor.name = unit.id
		add_child(actor)
		actor.setup(scenes[unit.definition_id], catalog[unit.definition_id], random.randf())
		var side := -1.0 if unit.team == "friendly" else 1.0
		var index: int = unit.deployment_index
		actor.position = Vector3(side * (3.0 + floori(index / 6.0) * 2.0), 0, (index % 6 - 2.5) * 2.0)
		actor.rotation.y = -side * PI / 2.0
		actors.append(actor)
		if actors.size() % 4 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return
	ready_for_test = true
