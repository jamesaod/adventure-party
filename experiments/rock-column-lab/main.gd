extends Node3D

const RADIUS := 0.78
const MAP_RADIUS := 8
const Terrain = preload("res://procedural_terrain.gd")
const DIRECTIONS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]
var ramps: Dictionary = {}
var ramp_length := OptionButton.new()
var preview_cursors: Array[MeshInstance3D] = []
const PathSurface = preload("res://path_ramp_surface.gd")
var draft: Array[Vector2i] = []
var draft_base := 0.0
var path_status := Label.new()
var panning := false
var orbiting := false
var pan_anchor := Vector3.ZERO
var sun := DirectionalLight3D.new()
var shadows_toggle := CheckBox.new()
var original_builder: RefCounted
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
	material = ShaderMaterial.new()
	material.shader = load("res://rock.gdshader")
	material.set_shader_parameter("granite", load("res://granite.png"))
	material.set_shader_parameter("grass", load("res://grass.png"))
	material.set_shader_parameter("crevices", load("res://crevices.png"))
	material.set_shader_parameter("use_baked_crevices", true)
	material.set_shader_parameter("geometric_projection", false)
	material.set_shader_parameter("explicit_top_mask", false)
	material.set_shader_parameter("grass_enabled", false)
	ramp_material = material.duplicate()
	ramp_material.set_shader_parameter("force_grass", true)
	ramp_material.set_shader_parameter("grass_enabled", true)
	ramp_material.set_shader_parameter("use_baked_crevices", false)
	original_builder = preload("res://original_rock_terrain.gd").new(source_mesh,material,ramp_material)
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
	sun.rotation_degrees = Vector3(-40, 145, 0)
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.15
	sun.directional_shadow_max_distance = 60.0
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	floor_mesh.position.y = 0.0
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_texture = load("res://grass.png")
	ground_material.uv1_scale = Vector3(40.0 / 3.0, 40.0 / 3.0, 1)
	ground_material.roughness = 1.0
	ground_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	floor_mesh.material_override = ramp_material.duplicate()
	floor_mesh.material_override.set_shader_parameter("explicit_top_mask",false)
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
	preview_cursors.append(cursor)
	preview_cursors.append(second_cursor)
	for i in range(22):
		var marker := MeshInstance3D.new()
		marker.mesh = cylinder
		marker.material_override = cursor_mat
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(marker)
		preview_cursors.append(marker)
	make_ui()
	await path_example()
	if "--path-test" in OS.get_cmdline_user_args():
		await path_test()
	if "--input-test" in OS.get_cmdline_user_args():
		await input_test()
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
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330,690)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var title := Label.new()
	title.text = "ROCK PATH LAB 08"
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	var help := Label.new()
	help.text = "Left: place / trace | Delete: erase\nRight drag: pan | Middle drag: orbit\nWheel: zoom at cursor | Ctrl+Z: undo\nR: rotate straight ramp 60 degrees"
	box.add_child(help)
	brush.add_item("Platform (one hex)")
	brush.add_item("Straight ramp (+1 level)")
	brush.add_item("Draw ramp path (+1 level)")
	brush.add_item("Eraser")
	brush.item_selected.connect(func(index: int):
		height_control.min_value = 1 if index == 0 else 0
		height_control.max_value = 5 if index == 0 else 4
		if index == 0 and height_control.value < 1: height_control.value = 1
		ramp_length.visible = index == 1
		facing.visible = index == 1
		cancel_path())
	box.add_child(brush)
	for length in [3,4,5,6]: ramp_length.add_item("Ramp length: %d hexes" % length,length)
	box.add_child(ramp_length)
	for i in range(6): facing.add_item("Ramp uphill direction: %d degrees" % (i * 60))
	box.add_child(facing)
	path_status.text = "Path: click neighboring hexes."
	path_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	path_status.custom_minimum_size.x = 310
	box.add_child(path_status)
	var path_buttons := HBoxContainer.new()
	box.add_child(path_buttons)
	for spec in [["Build [Enter]",commit_path],["Back",back_path],["Cancel [Esc]",cancel_path]]:
		var button := Button.new()
		button.text = spec[0]
		button.pressed.connect(spec[1])
		path_buttons.add_child(button)
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = "Platform / ramp start level "
	row.add_child(label)
	height_control.min_value = 0
	height_control.max_value = 4
	height_control.step = 1
	height_control.value = 0
	row.add_child(height_control)
	var rule := Label.new()
	rule.text = "Ramp end = start + 1 | 1 level = 1 m"
	box.add_child(rule)
	merge_toggle.text = "Remove internal geometry"
	merge_toggle.button_pressed = true
	merge_toggle.toggled.connect(func(_value: bool): rebuild())
	box.add_child(merge_toggle)
	var grass_toggle := CheckBox.new()
	grass_toggle.text = "Grass on upward surfaces"
	grass_toggle.button_pressed = true
	grass_toggle.toggled.connect(func(value: bool):
		material.set_shader_parameter("grass_enabled", false)
		ramp_material.set_shader_parameter("grass_enabled", value))
	box.add_child(grass_toggle)
	shadows_toggle.text = "Terrain shadows"
	shadows_toggle.button_pressed = true
	shadows_toggle.toggled.connect(func(enabled: bool): sun.shadow_enabled = enabled)
	box.add_child(shadows_toggle)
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
	for spec in [["Curved path example",path_example],["Straight ramp example", ramp_example], ["Platform example", reset_example], ["Clear map", clear_map], ["Save layout", save_layout], ["Load layout", load_layout]]:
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

func save_layout(path: String = "user://rock-terrain-layout-v4.json") -> void:
	var rows: Array = []
	for cell in cells:
		rows.append([cell.x, cell.y, cells[cell]])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		var ramp_rows: Array = []
		for anchor in ramps:
			var row: Array = [anchor.x,anchor.y,ramps[anchor].direction,ramps[anchor].length,ramps[anchor].base]
			if ramps[anchor].has("path"):
				var route: Array = []
				for cell in ramps[anchor].path: route.append([cell.x,cell.y])
				row.append(route)
			ramp_rows.append(row)
		file.store_string(JSON.stringify({"version": 4, "cells": rows, "ramps": ramp_rows}, "\t"))
		status.text += "\nLayout saved."

func load_layout(path: String = "user://rock-terrain-layout-v4.json") -> void:
	if busy: return
	if not FileAccess.file_exists(path) and path == "user://rock-terrain-layout-v4.json": path = "user://rock-terrain-layout-v3.json"
	if not FileAccess.file_exists(path): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or (data.get("version") != 3 and data.get("version") != 4) or not data.get("cells") is Array or not data.get("ramps") is Array:
		status.text = "Use Lab 03 to open imported-ramp layouts."
		return
	var loaded: Dictionary = {}
	var loaded_ramps: Dictionary = {}
	var occupied: Dictionary = {}
	for row in data.cells:
		if not valid_row(row,3): return
		var cell := Vector2i(int(row[0]),int(row[1]))
		if not valid_cell(cell) or row[2] < 1 or row[2] > 5 or occupied.has(cell): return
		loaded[cell] = float(row[2])
		occupied[cell] = true
	for row in data.ramps:
		if not row is Array or row.size() not in [5,6] or not valid_row(row.slice(0,5),5): return
		if row[2] < 0 or row[2] > 5 or row[4] < 0 or row[4] > 4: return
		var anchor := Vector2i(int(row[0]),int(row[1]))
		var spec := {"direction":int(row[2]),"length":int(row[3]),"base":float(row[4])}
		if row.size() == 6:
			if not row[5] is Array: return
			var route: Array[Vector2i] = []
			for point in row[5]:
				if not valid_row(point,2): return
				route.append(Vector2i(int(point[0]),int(point[1])))
			if PathSurface.validate(route) != "" or route[0] != anchor or route.size() != spec.length: return
			spec.path = route
		elif spec.length < 3 or spec.length > 6: return
		for cell in Terrain.footprint(anchor,spec):
			if not valid_cell(cell) or occupied.has(cell): return
			occupied[cell] = true
		loaded_ramps[anchor] = spec
	cancel_path()
	remember()
	cells = loaded
	ramps = loaded_ramps
	await rebuild()

func valid_row(row: Variant, count: int) -> bool:
	if not row is Array or row.size() != count: return false
	for value in row:
		if not (value is float or value is int) or not is_finite(float(value)) or value != int(value): return false
	return true

func _process(delta: float) -> void:
	if busy: return
	if not get_viewport().gui_get_focus_owner() is LineEdit:
		var movement := Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0, float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		target += movement.rotated(Vector3.UP, orbit) * delta * 5
		if movement.length_squared() > 0: update_camera()
	var mouse := get_viewport().get_mouse_position()
	hovered = pick_cell(mouse)
	var spec := brush_spec()
	var visible_preview := valid_cell(hovered) and get_viewport().gui_get_hovered_control() == null
	for i in preview_cursors.size():
		var marker := preview_cursors[i]
		if brush.selected == 2:
			marker.visible = i < draft.size()
			if marker.visible: marker.position = center(draft[i])+Vector3(0,draft_base+(i+0.5)/maxf(1,draft.size())+0.04,0)
		else:
			marker.visible = visible_preview and (i == 0 or (brush.selected == 1 and i < spec.length))
			var cell: Vector2i = hovered+DIRECTIONS[facing.selected]*i
			var level: float = height_control.value
			if brush.selected == 1: level += (i+0.5)/float(spec.length)
			marker.position = center(cell)+Vector3(0,level+0.025,0)

func pick_cell(mouse: Vector2) -> Vector2i:
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+direction*150)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var point := origin+direction*(-origin.y/direction.y)
	if not hit.is_empty(): point = hit.position
	return hex_at(point)

func brush_spec() -> Dictionary:
	return {"direction":facing.selected,"length":ramp_length.get_selected_id(),"base":height_control.value}

func valid_placement(anchor: Vector2i, spec: Dictionary) -> bool:
	for cell in Terrain.footprint(anchor,spec):
		if not valid_cell(cell): return false
	return true

func camera_plane_point(mouse: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	return origin+ray*((target.y-origin.y)/ray.y)

func _input(event: InputEvent) -> void:
	# Releases may occur over the menu; never leave a drag stuck on.
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT: panning = false
		if event.button_index == MOUSE_BUTTON_MIDDLE: orbiting = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if panning:
			target += pan_anchor-camera_plane_point(event.position)
			update_camera()
		elif orbiting:
			orbit -= event.relative.x*0.008
			tilt = clampf(tilt+event.relative.y*0.006,0.2,1.5)
			update_camera()
		elif not busy and brush.selected == 2 and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			append_path(pick_cell(event.position))
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			panning = true
			pan_anchor = camera_plane_point(event.position)
			return
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			orbiting = true
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var before := camera_plane_point(event.position)
			distance = clampf(distance*(0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1),4,35)
			update_camera()
			target += before-camera_plane_point(event.position)
			update_camera()
			return
		if busy: return
		get_viewport().gui_release_focus()
		hovered = pick_cell(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT and valid_cell(hovered):
			if brush.selected == 2:
				append_path(hovered)
				return
			if brush.selected == 1 and not valid_placement(hovered,brush_spec()): return
			remember()
			erase_at(hovered)
			if brush.selected == 0: cells[hovered] = height_control.value
			elif brush.selected == 1:
				var spec := brush_spec()
				for cell in Terrain.footprint(hovered,spec): erase_at(cell)
				ramps[hovered] = spec
			await rebuild()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE: cancel_path()
		elif event.keycode == KEY_BACKSPACE and not draft.is_empty(): back_path()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not draft.is_empty(): await commit_path()
		elif not busy and event.keycode == KEY_DELETE and valid_cell(hovered):
			remember(); erase_at(hovered); await rebuild()
		elif event.keycode == KEY_R and brush.selected == 1: facing.selected = (facing.selected+1)%6
		elif not busy and event.keycode == KEY_Z and event.ctrl_pressed and not history.is_empty():
			cancel_path()
			var previous: Dictionary = history.pop_back()
			cells = previous.cells; ramps = previous.ramps
			await rebuild()

func append_path(cell: Vector2i) -> void:
	if not valid_cell(cell):
		path_status.text = "That hex is outside the test map."
		return
	if not draft.is_empty() and draft[-1] == cell: return
	var candidate := draft.duplicate()
	candidate.append(cell)
	var error := PathSurface.validate(candidate) if candidate.size() > 1 else ""
	if error != "":
		path_status.text = error
		return
	if draft.is_empty(): draft_base = height_control.value
	draft.append(cell)
	path_status.text = "%d hexes | level %d to %d | Enter to build" % [draft.size(),draft_base,draft_base+1]

func cancel_path() -> void:
	draft.clear()
	path_status.text = "Path: click or drag through neighboring hexes."

func back_path() -> void:
	if not draft.is_empty(): draft.pop_back()
	path_status.text = "%d path hexes | Enter builds; Esc cancels" % draft.size()

func commit_path() -> void:
	if busy: return
	var error := PathSurface.validate(draft)
	if error != "":
		path_status.text = error
		return
	remember()
	for cell in draft: erase_at(cell)
	var route := draft.duplicate()
	ramps[route[0]] = {"path":route,"base":draft_base,"length":route.size(),"direction":DIRECTIONS.find(route[1]-route[0])}
	cancel_path()
	await rebuild()

func path_example() -> void:
	if busy: return
	remember()
	cells.clear(); ramps.clear()
	var route: Array[Vector2i] = [Vector2i(-3,0),Vector2i(-2,0),Vector2i(-1,0),Vector2i(-1,1),Vector2i(-1,2),Vector2i(-2,3)]
	ramps[route[0]] = {"path":route,"base":0.0,"length":route.size(),"direction":0}
	cells[Vector2i(-3,4)] = 1.0
	brush.selected = 2
	ramp_length.hide(); facing.hide()
	cancel_path()
	distance = 12
	target = Vector3(-2,0.5,1)
	update_camera()
	await rebuild()

func erase_at(cell: Vector2i) -> void:
	cells.erase(cell)
	for anchor in ramps.keys():
		if cell in Terrain.footprint(anchor,ramps[anchor]): ramps.erase(anchor)

func ramp_example() -> void:
	if busy: return
	remember()
	cells.clear()
	ramps.clear()
	var length := ramp_length.get_selected_id()
	var base := height_control.value
	var anchor := Vector2i(-length/2,0)
	ramps[anchor] = {"direction":0,"length":length,"base":base}
	var end := anchor+Vector2i(length,0)
	for cell in [end,end+Vector2i(1,0),end+Vector2i(0,1),end+Vector2i(1,-1)]: cells[cell] = base+1
	if base > 0:
		cells[anchor-Vector2i(1,0)] = base
		cells[anchor-Vector2i(2,0)] = base
	brush.selected = 1
	facing.selected = 0
	distance = maxf(11.0,length*1.8+4.0)
	target = Vector3(0,base+0.5,0)-Vector3(cos(orbit),0,-sin(orbit))*distance*0.13
	update_camera()
	await rebuild()

func layout_key() -> String:
	var keys: Array = cells.keys()
	keys.sort()
	var key := str(merge_toggle.button_pressed)
	for cell in keys: key += ":%d,%d,%s" % [cell.x, cell.y, cells[cell]]
	keys = ramps.keys()
	keys.sort()
	for anchor in keys:
		key += ":r%d,%d,%d,%d,%s" % [anchor.x,anchor.y,ramps[anchor].direction,ramps[anchor].length,ramps[anchor].base]
		if ramps[anchor].has("path"): key += str(ramps[anchor].path)
	return key

func rebuild() -> void:
	if busy: return
	busy = true
	merge_toggle.disabled = true
	cursor.visible = false
	for marker in preview_cursors: marker.visible = false
	status.text = "Baking changed layout..."
	var started := Time.get_ticks_usec()
	var key := layout_key()
	var result: Mesh
	if cache.has(key):
		result = cache[key]
	elif not cells.is_empty() or not ramps.is_empty():
		result = await original_builder.build(self,cells,ramps,merge_toggle.button_pressed)
		result = preload("res://mesh_finish.gd").finish(result)
		result = original_builder.correct_cap_normals(result,cells,ramps)
		bake_count += 1
		if result != null:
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
	status.text = "%d platforms + %d ramps\n%d rendered triangles\nLast edit: %.0f ms | cached until edited" % [cells.size(),ramps.size(),triangle_count(result),last_build_ms]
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
	for length in [3,4,5,6]:
		ramp_length.select(length-3)
		height_control.value = 0
		await ramp_example()
		check(baked.mesh != null,"Original mesh ramp must build")
		var anchor: Vector2i = ramps.keys()[0]
		var low := center(anchor)-Vector3(Terrain.STEP*0.5,0,0)
		var high := center(anchor+Vector2i(length-1,0))+Vector3(Terrain.STEP*0.5,0,0)
		var tester = preload("res://procedural_terrain_test.gd")
		check(absf(tester.surface_height(baked.mesh,low)) < 0.0001,"Cut ramp low endpoint")
		check(absf(tester.surface_height(baked.mesh,high)-1) < 0.0001,"Cut ramp high endpoint")
		for offset in [-0.001,0.001]:
			var expected: float = 1.0+minf(offset,0)/(length*Terrain.STEP)
			check(absf(tester.surface_height(baked.mesh,high+Vector3(offset,0,0))-expected) < 0.0001,"Cut upper join must be flush")
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://original-rock-ramp-%d.png" % length)
		if length == 4:

			var rock_faces: Array = []
			for i in baked.mesh.get_surface_count():
				if baked.mesh.surface_get_material(i) == material:
					var surface := ArrayMesh.new()
					surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,baked.mesh.surface_get_arrays(i))
					for v in surface.get_faces(): rock_faces.append([v.x,v.y,v.z])
			var originals: Array = []
			for v in original_builder.source_faces: originals.append([v.x,v.y,v.z])
			FileAccess.open("user://original-rock-proof.json",FileAccess.WRITE).store_string(JSON.stringify({"source":originals,"rock":rock_faces}))
		var count := bake_count
		await rebuild()
		check(bake_count == count,"Cache must prevent repeated boolean cuts")
	# Raised and rotated ramps exercise the same cutter in all remaining directions.
	for direction in range(1,6):
		cells.clear()
		var dir: Vector2i = DIRECTIONS[direction]
		ramps = {Vector2i.ZERO:{"length":4,"direction":direction,"base":1.0}}
		cells[-dir] = 1.0
		cells[dir*4] = 2.0
		await rebuild()
		var axis := center(dir).normalized()
		var tester = preload("res://procedural_terrain_test.gd")
		check(absf(tester.surface_height(baked.mesh,-axis*Terrain.STEP*0.5)-1) < 0.0001,"Rotated raised low endpoint")
		check(absf(tester.surface_height(baked.mesh,center(dir*3)+axis*Terrain.STEP*0.5)-2) < 0.0001,"Rotated raised high endpoint")
	var key := layout_key()
	save_layout("user://original-rock-self-test.json")
	cells.clear(); ramps.clear()
	await load_layout("user://original-rock-self-test.json")
	check(layout_key() == key,"Original-rock layout save/load")
	DirAccess.remove_absolute("user://original-rock-self-test.json")
	var count := bake_count
	crevice_slider.value = 80
	check(bake_count == count,"Crevice adjustment must not recut geometry")
	if failures.is_empty(): print("ORIGINAL_ROCK_RAMPS_PASS 9 layouts; endpoints, cache, save/load")
	get_tree().quit(0 if failures.is_empty() else 1)

func dispatch_click(position: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = get_viewport().get_stretch_transform() * position
	event.global_position = event.position
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	while busy: await get_tree().process_frame
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame

func input_test() -> void:
	brush.selected = 0
	brush.item_selected.emit(0)
	check(height_control.value >= 1,"Column brush must not inherit zero level")
	var cell := Vector2i(0,-3)
	# Deliberately stale hover: the click itself must decide the cell.
	hovered = Vector2i(99,99)
	await dispatch_click(camera.unproject_position(center(cell)))
	check(cells.has(cell),"Actual mouse dispatch must place a column")
	brush.selected = 1
	brush.item_selected.emit(1)
	height_control.value = 0
	ramp_length.select(0)
	facing.selected = 0
	var anchor := Vector2i(2,2)
	await dispatch_click(camera.unproject_position(center(anchor)))
	check(ramps.has(anchor),"Actual mouse dispatch must place a ramp")
	brush.selected = 3
	brush.item_selected.emit(3)
	await dispatch_click(camera.unproject_position(center(anchor)))
	check(not ramps.has(anchor),"Eraser click must remove ramp")
	var count := cells.size()+ramps.size()
	await dispatch_click(Vector2(30,35))
	check(cells.size()+ramps.size() == count,"Menu clicks must not edit terrain")
	get_window().size = Vector2i(1440,900)
	await get_tree().process_frame
	brush.selected = 0
	brush.item_selected.emit(0)
	cell = Vector2i(2,-3)
	await dispatch_click(camera.unproject_position(center(cell)))
	check(cells.has(cell),"Placement must work in resized window")
	check(sun.shadow_enabled and shadows_toggle.button_pressed,"Shadows default on")
	height_control.value = 2
	await ramp_example()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var on_image := get_viewport().get_texture().get_image()
	on_image.save_png("user://lab07-shadows-on.png")
	shadows_toggle.button_pressed = false
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var off_image := get_viewport().get_texture().get_image()
	off_image.save_png("user://lab07-shadows-off.png")
	check(on_image.get_data() != off_image.get_data(),"Shadow toggle must change rendered pixels")
	shadows_toggle.button_pressed = true
	if failures.is_empty(): print("PLACEMENT_AND_SHADOWS_PASS")
	get_tree().quit(0 if failures.is_empty() else 1)

func path_test() -> void:
	var route: Array = ramps.values()[0].path.duplicate()
	check(PathSurface.validate(route).is_empty(),"Curved route valid")
	check(not PathSurface.validate([Vector2i.ZERO,Vector2i(2,0)]).is_empty(),"Reject skipped hex")
	check(not PathSurface.validate([Vector2i.ZERO,Vector2i(1,0),Vector2i.ZERO]).is_empty(),"Reject loops")
	var field = PathSurface.new(route,0.0)
	var tester = preload("res://procedural_terrain_test.gd")
	check(absf(tester.surface_height(baked.mesh,field.entrance)) < 0.0001,"Path entrance at base")
	check(absf(tester.surface_height(baked.mesh,field.exit_point)-1) < 0.0001,"Path rises exactly one elevation")
	for point in field.points:
		var actual: float = tester.surface_height(baked.mesh,point)
		check(is_finite(actual) and absf(actual-field.height_at(point)) < 0.015,"Continuous curved grass surface")
	var rock_faces: Array = []
	for i in baked.mesh.get_surface_count():
		if baked.mesh.surface_get_material(i) == material:
			var surface := ArrayMesh.new()
			surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,baked.mesh.surface_get_arrays(i))
			for v in surface.get_faces(): rock_faces.append([v.x,v.y,v.z])
	var originals: Array = []
	for v in original_builder.source_faces: originals.append([v.x,v.y,v.z])
	FileAccess.open("user://original-rock-proof.json",FileAccess.WRITE).store_string(JSON.stringify({"source":originals,"rock":rock_faces}))
	var key := layout_key()
	save_layout("user://path-test.json")
	cells.clear(); ramps.clear()
	await load_layout("user://path-test.json")
	check(layout_key() == key,"Path save/load preserves route")
	var count := bake_count
	await rebuild()
	check(bake_count == count,"Path geometry cached")
	append_path(Vector2i(2,-3)); append_path(Vector2i(3,-3))
	check(draft.size() == 2 and bake_count == count,"Draft tracing does not rebuild")
	back_path()
	check(draft.size() == 1,"Back removes last path hex")
	cancel_path()
	check(draft.is_empty(),"Cancel removes draft")
	var before := layout_key()
	await dispatch_click(Vector2(850,400),MOUSE_BUTTON_RIGHT)
	check(layout_key() == before,"Right click does not erase")

	var mouse := Vector2(850,400)
	var world_before := camera_plane_point(mouse)
	await dispatch_click(mouse,MOUSE_BUTTON_WHEEL_UP)
	check(camera_plane_point(mouse).distance_to(world_before) < 0.0001,"Zoom preserves cursor world point")
	var press := InputEventMouseButton.new()
	press.position = get_viewport().get_stretch_transform()*mouse
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	Input.parse_input_event(press.duplicate())
	await get_tree().process_frame
	var motion := InputEventMouseMotion.new()
	motion.position = get_viewport().get_stretch_transform()*(mouse+Vector2(60,30))
	motion.relative = get_viewport().get_stretch_transform().basis_xform(Vector2(60,30))
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(motion.duplicate())
	await get_tree().process_frame
	check(camera_plane_point(mouse+Vector2(60,30)).distance_to(world_before) < 0.0001,"Pan follows pointer")
	press.pressed = false
	Input.parse_input_event(press.duplicate())
	await get_tree().process_frame
	check(not panning,"Pan release clears drag")
	var old_orbit := orbit
	press.button_index = MOUSE_BUTTON_MIDDLE
	press.pressed = true
	Input.parse_input_event(press.duplicate())
	await get_tree().process_frame
	motion.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	Input.parse_input_event(motion.duplicate())
	await get_tree().process_frame
	check(orbit != old_orbit,"Middle drag orbits")
	press.pressed = false
	Input.parse_input_event(press.duplicate())
	orbit = old_orbit
	update_camera()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://rock-path-lab-08.png")
	# Trace a fresh two-cell ramp using actual dispatched clicks and Enter.
	cells.clear(); ramps.clear()
	await rebuild()
	brush.selected = 2
	await dispatch_click(camera.unproject_position(center(Vector2i(2,-3))))
	await dispatch_click(camera.unproject_position(center(Vector2i(3,-3))))
	check(draft.size() == 2,"Mouse traces neighboring cells")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	await get_tree().process_frame
	while busy: await get_tree().process_frame
	check(ramps.has(Vector2i(2,-3)) and draft.is_empty(),"Enter commits traced ramp")

	DirAccess.remove_absolute("user://path-test.json")
	if failures.is_empty(): print("ROCK_PATH_PASS endpoints, curved surface, cache, save/load, draft, right click")
	get_tree().quit(0 if failures.is_empty() else 1)
