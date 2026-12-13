extends Node3D

const RADIUS := 0.78
const MAP_RADIUS := 5
const DIRECTIONS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
var ramps: Dictionary = {}
var ramp_mesh: Mesh
var ramp_material: ShaderMaterial
var brush := OptionButton.new()
var facing := OptionButton.new()
var second_cursor := MeshInstance3D.new()
var cells: Dictionary = {}
var history: Array[Dictionary] = []
var source_mesh: Mesh
var material: ShaderMaterial
var baked := MeshInstance3D.new()
var body := StaticBody3D.new()
var camera := Camera3D.new()
var cursor := MeshInstance3D.new()
var status := Label.new()
var height_control := SpinBox.new()
var crevice_slider := HSlider.new()
var merge_toggle := CheckBox.new()
var busy := false
var hovered := Vector2i(999, 999)
var orbit := -0.65
var tilt := 0.85
var distance := 12.0
var target := Vector3(0, 0.6, 0)
var cache: Dictionary = {}
var last_build_ms := 0.0
var bake_count := 0
var failures: Array[String] = []

func _ready() -> void:
	var imported: Node = load("res://column.glb").instantiate()
	source_mesh = find_mesh(imported)
	imported.free()
	var ramp_import: Node = load("res://ramp.glb").instantiate()
	ramp_mesh = find_mesh(ramp_import)
	ramp_import.free()
	if source_mesh == null:
		push_error("Column import contains no mesh")
		get_tree().quit(1)
		return
	material = ShaderMaterial.new()
	material.shader = load("res://rock.gdshader")
	material.set_shader_parameter("granite", load("res://granite.png"))
	material.set_shader_parameter("grass", load("res://grass.png"))
	material.set_shader_parameter("crevices", load("res://crevices.png"))
	ramp_material = material.duplicate()
	ramp_material.set_shader_parameter("crevices", load("res://ramp-crevices.png"))
	add_child(baked)
	add_child(body)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("aabac6")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("c5d8ee")
	environment.environment.ambient_light_energy = 0.35
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(28, 28)
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.025
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_texture = load("res://grass.png")
	ground_material.uv1_scale = Vector3(28.0 / 3.0, 28.0 / 3.0, 1)
	ground_material.roughness = 1.0
	ground_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	floor_mesh.material_override = ground_material
	add_child(floor_mesh)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.cull_mask = 1
	camera.far = 150
	add_child(camera)
	camera.make_current()
	update_camera()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = RADIUS
	cylinder.bottom_radius = RADIUS
	cylinder.height = 0.025
	cylinder.radial_segments = 6
	cursor.mesh = cylinder
	var cursor_mat := StandardMaterial3D.new()
	cursor_mat.albedo_color = Color(0.9, 0.72, 0.12, 0.4)
	cursor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cursor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cursor.material_override = cursor_mat
	cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cursor)
	second_cursor.mesh = cylinder
	second_cursor.material_override = cursor_mat
	second_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(second_cursor)
	make_ui()
	await ramp_example()
	if "--self-test" in OS.get_cmdline_user_args():
		await self_test()

func find_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return node.mesh
	for child in node.get_children():
		var result := find_mesh(child)
		if result != null:
			return result
	return null

func center(cell: Vector2i) -> Vector3:
	return Vector3(sqrt(3.0) * RADIUS * (cell.x + cell.y * 0.5), 0, 1.5 * RADIUS * cell.y)

func hex_at(point: Vector3) -> Vector2i:
	var q := (sqrt(3.0) / 3.0 * point.x - point.z / 3.0) / RADIUS
	var r := (2.0 / 3.0 * point.z) / RADIUS
	var x := roundi(q)
	var z := roundi(r)
	var y := roundi(-q - r)
	var dx := absf(x - q)
	var dz := absf(z - r)
	var dy := absf(y + q + r)
	if dx > dy and dx > dz:
		x = -y - z
	elif dz > dy:
		z = -x - y
	return Vector2i(x, z)

func valid_cell(cell: Vector2i) -> bool:
	return maxi(maxi(absi(cell.x), absi(cell.y)), absi(cell.x + cell.y)) <= MAP_RADIUS

func update_camera() -> void:
	camera.size = distance
	camera.position = target + Vector3(sin(orbit) * cos(tilt), sin(tilt), cos(orbit) * cos(tilt)) * 30.0
	camera.look_at(target)

func make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size.x = 300
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.11, 0.86)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "ROCK TERRAIN LAB 03"
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	var help := Label.new()
	help.text = "Left click: place / set height\nRight click: remove column\nMiddle drag: orbit | Wheel: zoom\nW A S D: pan | Z: undo"
	box.add_child(help)
	brush.add_item("Column (one hex)")
	brush.add_item("Ramp (two hexes)")
	box.add_child(brush)
	for i in range(6): facing.add_item("Ramp uphill direction: %d degrees" % (i * 60))
	box.add_child(facing)
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = "Height / ramp rise (m) "
	row.add_child(label)
	height_control.min_value = 1
	height_control.max_value = 5
	height_control.step = 0.5
	height_control.value = 2
	row.add_child(height_control)
	merge_toggle.text = "Remove internal geometry"
	merge_toggle.button_pressed = true
	merge_toggle.toggled.connect(func(_value: bool): rebuild())
	box.add_child(merge_toggle)
	var grass_toggle := CheckBox.new()
	grass_toggle.text = "Grass on upward surfaces"
	grass_toggle.button_pressed = true
	grass_toggle.toggled.connect(func(value: bool):
		material.set_shader_parameter("grass_enabled", value)
		ramp_material.set_shader_parameter("grass_enabled", value))
	box.add_child(grass_toggle)
	var crevice_label := Label.new()
	crevice_label.text = "Crevice darkness: 60%"
	box.add_child(crevice_label)
	crevice_slider.min_value = 0
	crevice_slider.max_value = 100
	crevice_slider.value = 60
	crevice_slider.custom_minimum_size.x = 260
	crevice_slider.value_changed.connect(func(value: float):
		material.set_shader_parameter("crevice_darkness", value / 100.0)
		ramp_material.set_shader_parameter("crevice_darkness", value / 100.0)
		crevice_label.text = "Crevice darkness: %d%%" % value)
	box.add_child(crevice_slider)
	for spec in [["Ramp + platform example", ramp_example], ["Reset column example", reset_example], ["Clear map", clear_map], ["Save layout", save_layout], ["Load layout", load_layout]]:
		var button := Button.new()
		button.text = spec[0]
		button.pressed.connect(spec[1])
		box.add_child(button)
	status.text = "Preparing mesh..."
	box.add_child(status)

func preset() -> void:
	ramps.clear()
	cells.clear()
	for c in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]:
		cells[c] = 2.0
	cells[Vector2i(0,0)] = 3.0
	cells[Vector2i(2,0)] = 1.0
	cells[Vector2i(3,0)] = 1.0
	cells[Vector2i(-3,-1)] = 1.0
	cells[Vector2i(-3,0)] = 2.0
	cells[Vector2i(-3,1)] = 3.0

func remember() -> void:
	history.append({"cells": cells.duplicate(true), "ramps": ramps.duplicate(true)})
	if history.size() > 50:
		history.pop_front()

func reset_example() -> void:
	if busy: return
	remember()
	preset()
	await rebuild()

func clear_map() -> void:
	if busy: return
	remember()
	cells.clear()
	ramps.clear()
	await rebuild()

func save_layout(path: String = "user://rock-layout.json") -> void:
	var rows: Array = []
	for cell in cells:
		rows.append([cell.x, cell.y, cells[cell]])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		var ramp_rows: Array = []
		for anchor in ramps: ramp_rows.append([anchor.x,anchor.y,ramps[anchor].direction,ramps[anchor].height])
		file.store_string(JSON.stringify({"version": 2, "cells": rows, "ramps": ramp_rows}, "\t"))
		status.text += "\nLayout saved."

func load_layout(path: String = "user://rock-layout.json") -> void:
	if busy or not FileAccess.file_exists(path): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or (data.get("version") != 1 and data.get("version") != 2) or not data.get("cells") is Array: return
	var loaded: Dictionary = {}
	for row in data.cells:
		if not row is Array or row.size() != 3: return
		for item in row:
			if not (item is float or item is int): return
		var cell := Vector2i(int(row[0]), int(row[1]))
		if not valid_cell(cell) or not is_finite(float(row[2])) or row[2] < 1 or row[2] > 5: return
		loaded[cell] = float(row[2])
	var loaded_ramps: Dictionary = {}
	var occupied := loaded.duplicate()
	if data.get("version") == 2:
		if not data.get("ramps") is Array: return
		for row in data.ramps:
			if not row is Array or row.size() != 4: return
			for item in row:
				if not (item is float or item is int) or not is_finite(float(item)): return
			if row[2] != int(row[2]) or row[2] < 0 or row[2] > 5 or row[3] < 1 or row[3] > 5: return
			var anchor := Vector2i(int(row[0]),int(row[1]))
			var end: Vector2i = anchor + DIRECTIONS[int(row[2])]
			if not valid_cell(anchor) or not valid_cell(end) or occupied.has(anchor) or occupied.has(end): return
			occupied[anchor] = true
			occupied[end] = true
			loaded_ramps[anchor] = {"direction": int(row[2]), "height": float(row[3])}
	remember()
	ramps = loaded_ramps
	cells = loaded
	await rebuild()

func _process(delta: float) -> void:
	if busy: return
	if not get_viewport().gui_get_focus_owner() is LineEdit:
		var movement := Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0, float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		target += movement.rotated(Vector3.UP, orbit) * delta * 5
		if movement.length_squared() > 0: update_camera()
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 150)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = origin + direction * (-origin.y / direction.y)
	if not hit.is_empty(): point = hit.position
	hovered = hex_at(point)
	cursor.visible = valid_cell(hovered) and get_viewport().gui_get_hovered_control() == null
	cursor.position = center(hovered) + Vector3(0, float(cells.get(hovered, 0)) + 0.04, 0)
	var end: Vector2i = hovered + DIRECTIONS[facing.selected]
	second_cursor.visible = cursor.visible and brush.selected == 1 and valid_cell(end)
	second_cursor.position = center(end) + Vector3(0, height_control.value + 0.04, 0)

func _unhandled_input(event: InputEvent) -> void:
	if busy: return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		orbit -= event.relative.x * 0.008
		tilt = clampf(tilt + event.relative.y * 0.006, 0.2, 1.5)
		update_camera()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance * (0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 4, 35)
			update_camera()
		elif valid_cell(hovered) and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if event.button_index == MOUSE_BUTTON_LEFT and brush.selected == 1 and not valid_cell(hovered + DIRECTIONS[facing.selected]): return
			remember()
			erase_at(hovered)
			if event.button_index == MOUSE_BUTTON_LEFT:
				if brush.selected == 0: cells[hovered] = height_control.value
				else:
					erase_at(hovered + DIRECTIONS[facing.selected])
					ramps[hovered] = {"direction": facing.selected, "height": height_control.value}
			await rebuild()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z and not history.is_empty():
		var previous: Dictionary = history.pop_back()
		cells = previous.cells
		ramps = previous.ramps
		await rebuild()

func erase_at(cell: Vector2i) -> void:
	cells.erase(cell)
	for anchor in ramps.keys():
		if cell == anchor or cell == anchor + DIRECTIONS[ramps[anchor].direction]: ramps.erase(anchor)

func ramp_example() -> void:
	if busy: return
	remember()
	cells.clear()
	ramps = {Vector2i(-2,0): {"direction": 0, "height": 2.0}}
	for cell in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,-1)]: cells[cell] = 2.0
	brush.selected = 1
	await rebuild()

func pieces() -> Array:
	var list: Array = []
	for cell in cells:
		list.append({"mesh":source_mesh,"material":material,"transform":Transform3D(Basis.from_scale(Vector3(1,cells[cell],1)),center(cell))})
	for anchor in ramps:
		var spec: Dictionary = ramps[anchor]
		var end: Vector2i = anchor + DIRECTIONS[spec.direction]
		var delta := center(end)-center(anchor)
		var rotation := -atan2(delta.z,delta.x)
		var basis := Basis(Vector3.UP,rotation).scaled_local(Vector3(1,spec.height,1))
		list.append({"mesh":ramp_mesh,"material":ramp_material,"transform":Transform3D(basis,(center(anchor)+center(end))*.5)})
	return list

func layout_key() -> String:
	var keys: Array = cells.keys()
	keys.sort()
	var key := str(merge_toggle.button_pressed)
	for cell in keys: key += ":%d,%d,%s" % [cell.x, cell.y, cells[cell]]
	keys = ramps.keys()
	keys.sort()
	for anchor in keys: key += ":r%d,%d,%d,%s" % [anchor.x,anchor.y,ramps[anchor].direction,ramps[anchor].height]
	return key

func rebuild() -> void:
	if busy: return
	busy = true
	merge_toggle.disabled = true
	cursor.visible = false
	second_cursor.visible = false
	status.text = "Baking changed layout..."
	var started := Time.get_ticks_usec()
	var key := layout_key()
	var result: Mesh
	if cache.has(key):
		result = cache[key]
	elif not cells.is_empty() or not ramps.is_empty():
		if merge_toggle.button_pressed:
			var union := CSGCombiner3D.new()
			union.layers = 1 << 19
			union.calculate_tangents = false
			for piece in pieces():
				var shape := CSGMesh3D.new()
				shape.mesh = piece.mesh
				shape.material = piece.material
				shape.transform = piece.transform
				union.add_child(shape)
			add_child(union)
			await get_tree().process_frame
			await get_tree().process_frame
			result = union.bake_static_mesh()
			union.free()
		else:
			var combined := ArrayMesh.new()
			for piece in pieces():
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface.append_from(piece.mesh,0,piece.transform)
				surface.set_material(piece.material)
				surface.commit(combined)
			result = combined
		result = preload("res://mesh_finish.gd").finish(result)
		bake_count += 1
		if result != null and result.get_surface_count() > 0:
			if cache.size() >= 12: cache.erase(cache.keys()[0])
			cache[key] = result
	baked.mesh = result
	baked.material_override = null
	for child in body.get_children(): child.free()
	if result != null and result.get_surface_count() > 0:
		var collision := CollisionShape3D.new()
		collision.shape = result.create_trimesh_shape()
		body.add_child(collision)
	last_build_ms = (Time.get_ticks_usec() - started) / 1000.0
	status.text = "%d columns + %d ramps\n%d input / %d rendered triangles\nLast edit: %.0f ms | cached until edited" % [cells.size(), ramps.size(), cells.size() * 3000 + ramps.size() * triangle_count(ramp_mesh), triangle_count(result), last_build_ms]
	merge_toggle.disabled = false
	busy = false

func triangle_count(mesh: Mesh) -> int:
	if mesh == null: return 0
	return mesh.get_faces().size() / 3

func measures(mesh: Mesh) -> Vector2:
	var faces := mesh.get_faces()
	var area := 0.0
	var volume := 0.0
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		area += (b-a).cross(c-a).length() * 0.5
		volume += a.dot(b.cross(c)) / 6.0
	return Vector2(area, absf(volume))

func check(value: bool, description: String) -> void:
	if not value:
		failures.append(description)
		push_error(description)

func self_test() -> void:
	ramps.clear()
	for failure in preload("res://mesh_finish_test.gd").run(): check(false, failure)
	cells = {Vector2i.ZERO: 1.0}
	await rebuild()
	var single := measures(baked.mesh)
	check(single.y > 0.1, "Source mesh must have volume")
	cells[Vector2i(1,0)] = 1.0
	await rebuild()
	var pair := measures(baked.mesh)
	check(pair.y > single.y * 1.1 and pair.y < single.y * 1.98, "Adjacent columns must overlap and form a union")
	check(pair.x < single.x * 1.9, "Union must remove buried surface area")
	for neighbor in [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,1), Vector2i(-1,0), Vector2i(0,-1), Vector2i(1,-1)]:
		cells = {Vector2i.ZERO: 1.0, neighbor: 1.0}
		await rebuild()
		var joined := measures(baked.mesh)
		check(joined.x < single.x * 1.95 and joined.y > single.y, "All six neighbors must remove buried faces: " + str(neighbor))
	cells = {Vector2i.ZERO: 1.0}
	cells[Vector2i(1,0)] = 3.0
	await rebuild()
	check(baked.mesh.get_aabb().end.y > 2.95, "Exposed taller cliff must remain")
	check(measures(baked.mesh).y > pair.y, "Taller column volume must remain")
	cells.erase(Vector2i(1,0))
	await rebuild()
	check(absf(measures(baked.mesh).y - single.y) < 0.001, "Removing neighbor must restore original column")
	var previous_bakes := bake_count
	await rebuild()
	check(bake_count == previous_bakes, "Unchanged layout must reuse cached mesh")
	cells[Vector2i(3,0)] = 1.0
	await rebuild()
	check(absf(measures(baked.mesh).y - single.y * 2) < 0.01, "Disconnected columns must retain complete volume")
	for q in range(-5,6):
		for r in range(-5,6):
			var cell := Vector2i(q,r)
			check(hex_at(center(cell)) == cell, "Hex picking round trip")
	merge_toggle.set_pressed_no_signal(false)
	await rebuild()
	check(triangle_count(baked.mesh) == 6000, "Unmerged comparison must retain both original meshes")
	merge_toggle.set_pressed_no_signal(true)
	preset()
	await rebuild()
	previous_bakes = bake_count
	for frame in range(5): await get_tree().process_frame
	check(bake_count == previous_bakes, "Idle frames must not rebuild geometry")
	check(baked.mesh != null and triangle_count(baked.mesh) > 0, "Example must bake")
	print("ROCK_LAB_METRICS single=", single, " adjacent=", pair, " example_triangles=",triangle_count(baked.mesh)," edit_ms=",last_build_ms)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://rock-column-lab.png")
	var saved_mesh := baked.mesh
	previous_bakes = bake_count
	crevice_slider.value = 0
	check(is_zero_approx(material.get_shader_parameter("crevice_darkness")), "Crevice slider zero must disable darkening")
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://rock-crevices-off.png")
	crevice_slider.value = 80
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://rock-crevices-on.png")
	check(bake_count == previous_bakes and baked.mesh == saved_mesh, "Slider must not rebuild geometry")
	check(is_equal_approx(material.get_shader_parameter("crevice_darkness"), 0.8), "Crevice slider must update shading")

	distance = 6
	target = Vector3(0,1,0)
	update_camera()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://rock-crevices-close.png")
	await ramp_test()
	if failures.is_empty(): print("ROCK_LAB_PASS RAMPS_PASS")
	get_tree().quit(0 if failures.is_empty() else 1)

func ramp_test() -> void:
	cells.clear()
	var volume := 0.0
	for direction in range(6):
		ramps = {Vector2i.ZERO: {"direction":direction,"height":2.0}}
		await rebuild()
		var size := measures(baked.mesh)
		if direction == 0: volume = size.y
		check(absf(size.y-volume) < 0.01, "Rotation must preserve ramp volume")
		check(baked.mesh.get_aabb().end.y > 1.99, "Ramp must retain specified rise")
		var piece: Dictionary = pieces()[0]
		var uphill := center(DIRECTIONS[direction]).normalized()
		var high := Vector3.ZERO
		var low := Vector3.ZERO
		var vertices := ramp_mesh.get_faces()
		var min_x := INF
		var max_x := -INF
		for vertex in vertices:
			if vertex.x < min_x: min_x = vertex.x; low = piece.transform * vertex
			if vertex.x > max_x: max_x = vertex.x; high = piece.transform * vertex
		check((high-low).dot(uphill) > 3.0, "Uphill orientation must follow selected neighbor")
		erase_at(DIRECTIONS[direction])
		check(ramps.is_empty(), "Removing second occupied hex must remove whole ramp")
	await ramp_example()
	var merged_volume := measures(baked.mesh).y
	check(merged_volume < volume + measures(source_mesh).y * 8.0, "Ramp and platform overlap must be removed")
	check(baked.mesh.get_surface_count() == 2, "Ramp and column crevice materials must survive merging")
	var textures: Array = []
	for surface in baked.mesh.get_surface_count():
		textures.append(baked.mesh.surface_get_material(surface).get_shader_parameter("crevices"))
	check(textures.has(load("res://ramp-crevices.png")) and textures.has(load("res://crevices.png")), "Each asset must use its own UV crevice bake")
	var key := layout_key()
	save_layout("user://ramp-self-test.json")
	cells.clear()
	ramps.clear()
	await load_layout("user://ramp-self-test.json")
	check(layout_key() == key, "Mixed layouts must round-trip through save/load")
	DirAccess.remove_absolute("user://ramp-self-test.json")
	check(is_equal_approx(ramp_material.get_shader_parameter("crevice_darkness"),0.8), "Crevice slider must affect ramps too")
	distance = 8
	target = Vector3(-0.6,0.8,0)
	update_camera()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://rock-ramp-lab-03.png")
