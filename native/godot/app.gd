extends Node
## Application owns routing + editable setup. Session is a detached snapshot.
const Config = preload("res://encounter_config.gd")
const Preview = preload("res://hex_battlefield.gd")
var catalog: Dictionary = {}
var draft := Config.defaults()
var session: Dictionary = {}
var screen: Control
var screen_id := ""
var map_editor_view:Node3D
var editor_test_active=false
var editor_test_previous_draft:Dictionary={}
var preview: Node3D
var rows: VBoxContainer
var status: Label
var start_button: Button
var play_button: Button
var row_controls: Array = []

func _ready() -> void:
	if "--self-test" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
	for definition in manifest.units: catalog[definition.id] = definition
	load_workshop_overrides()
	var fighter = preload("res://creator/fighter.gd")
	catalog[fighter.ID] = fighter.definition()
	show_title()
	if "--head-review" in OS.get_cmdline_user_args():call_deferred("show_head_review")
	if "--bellwick" in OS.get_cmdline_user_args() or "--bellwick-check" in OS.get_cmdline_user_args(): call_deferred("show_bellwick")
	if "--storm-check" in OS.get_cmdline_user_args() or "--stormbloom" in OS.get_cmdline_user_args(): call_deferred("show_stormbloom")
	if "--alderwick-test" in OS.get_cmdline_user_args(): call_deferred("show_exploration_editor",true,true)
	if "--exploration-editor-test" in OS.get_cmdline_user_args(): call_deferred("show_exploration_editor", true)
	if "--flow-test" in OS.get_cmdline_user_args(): call_deferred("flow_test")
	if "--patrol-test" in OS.get_cmdline_user_args(): call_deferred("patrol_test")

func new_screen(id: String, heading: String) -> VBoxContainer:
	if is_instance_valid(map_editor_view) and map_editor_view.get_parent():
		map_editor_view.get_parent().remove_child(map_editor_view)
	if is_instance_valid(preview):
		preview.process_mode = Node.PROCESS_MODE_DISABLED
		preview.queue_free()
		preview = null
	if is_instance_valid(screen):
		screen.hide()
		screen.queue_free()
	screen_id = id
	screen = Control.new()
	var menu_theme := Theme.new()
	menu_theme.default_font=load("res://fonts/press-start-2p.ttf")
	menu_theme.default_font_size=10
	screen.theme=menu_theme
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_node("UI").add_child(screen)
	var background := ColorRect.new()
	background.color = Color("0b101b")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(background)
	if id == "encounter": background.hide()
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + edge, 16)
	var menu_panel:=PanelContainer.new();menu_panel.name="MenuPanel";screen.add_child(menu_panel)
	var fit_panel:=func():
		var available:=screen.size-Vector2(32,32)
		menu_panel.size=Vector2(minf(820 if id=="setup" else 600,available.x),minf(590 if id=="setup" else (610 if id=="title" else 480),available.y))
		menu_panel.position=(screen.size-menu_panel.size)*.5
	screen.resized.connect(fit_panel);fit_panel.call()
	menu_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	text(box, "ELEMENTAL PLANE ENGINE | LOCAL G062", 16, Color("73dce0"))
	text(box, heading, 20 if id == "encounter" else 24, Color("f3d477"))
	return box

func text(parent: Node, value: String, size := 12, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	if parent is VBoxContainer: label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", mini(size,14) if screen_id in ["title","setup"] and size<24 else size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func button(parent: Node, title: String, callback: Callable) -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size = Vector2(120, 28)
	item.pressed.connect(callback)
	parent.add_child(item)
	return item

func show_title() -> void:
	var box := new_screen("title", "ADVENTURE PARTY")
	text(box, "Prepare an encounter, choose its forces, and enter the native combat test.")
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	play_button = button(box, "Combat Test - Set Up Encounter", show_setup)
	button(box, "Explore Bellwick", show_bellwick)
	button(box, "Explore Stormbloom", show_stormbloom)
	button(box, "Explore Alderwick", show_exploration_editor.bind(false,true))
	button(box, "Exploration Test", show_exploration)
	button(box, "Exploration Map Editor", show_exploration_editor)
	button(box, "Map Editor", show_map_editor)
	button(box, "Character Creator", show_character_creator)
	button(box, "MOB Workshop", show_workshop)
	button(box, "MOB Graph Editor", show_mob_graph)
	if has_node("/root/WindowMode"):
		button(box, "Toggle Fullscreen (F11)", func():get_node("/root/WindowMode").toggle_fullscreen())
	button(box, "Quit", func(): get_tree().quit())
	text(box, "Native combat: movement, melee, bows and automated enemy turns.", 16)
	play_button.grab_focus()

func show_head_review() -> void:
	show_character_creator()
	screen.get_child(-1).open_head_review()

func show_character_creator() -> void:
	new_screen("creator","CHARACTER CREATOR")
	screen.get_node("MenuPanel").hide()
	var creator = load("res://creator/creator.gd").new()
	creator.back.connect(show_title)
	screen.add_child(creator)

func show_rowan() -> void:
	var config = Config.defaults()
	config.groups[0] = {"unit_id":"rowan-fighter","team":"friendly","count":1}
	launch_encounter(true,config)
	var field = preview
	while is_instance_valid(field) and field == preview and not field.ready_for_test:
		await get_tree().process_frame
	if not is_instance_valid(field) or field != preview or field.actors.is_empty(): return
	field.combat_camera.manual()
	var focus_point: Vector3 = field.actors[0].position + Vector3.UP*0.4
	field.camera.position = focus_point + Vector3(1,1,-1).normalized() * 44.0
	field.camera.look_at(focus_point)
	field.camera.size = 3.2

func show_setup() -> void:
	var box := new_screen("setup", "ENCOUNTER SETUP")
	text(box, "Choose your party and enemy forces. Friendly units are manual; Hostile units use AI.")
	var maps := OptionButton.new()
	maps.add_item("Validation field")
	maps.add_item("Old Tollhouse - closed-door encounter")
	maps.add_item("Outdoor stream - terrain, water, grass and trees")
	maps.select(2 if draft.map_id=="outdoor-field" else (1 if draft.map_id=="old-tollhouse" else 0))
	box.add_child(maps)
	maps.item_selected.connect(func(index): draft.map_id=["validation-field","old-tollhouse","outdoor-field"][index])
	var seed_row := HBoxContainer.new()
	box.add_child(seed_row)
	text(seed_row, "Map seed", 18)
	var seed := SpinBox.new()
	seed.max_value = 2147483647
	seed.value = draft.seed
	seed.custom_minimum_size.x = 150
	seed_row.add_child(seed)
	seed.value_changed.connect(func(value): draft.seed = int(value))
	var replay:=CheckButton.new();replay.text="Replay combat seed";seed_row.add_child(replay)
	var combat_seed:=SpinBox.new();combat_seed.name="CombatSeed";combat_seed.max_value=2147483647;combat_seed.custom_minimum_size.x=150
	combat_seed.value=int(draft.get("combat_seed",0));combat_seed.editable=draft.has("combat_seed");replay.button_pressed=combat_seed.editable;seed_row.add_child(combat_seed)
	combat_seed.tooltip_text="Leave replay off for fresh rolls each encounter. Enable and paste the combat seed from an attack log to replay."
	replay.toggled.connect(func(enabled):
		combat_seed.editable=enabled
		if enabled:draft.combat_seed=int(combat_seed.value)
		else:draft.erase("combat_seed")
		validate_setup())
	combat_seed.value_changed.connect(func(value):
		if replay.button_pressed:draft.combat_seed=int(value)
		validate_setup())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	row_controls.clear()
	for group in draft.groups: add_row(group)
	button(box, "+ Add Unit Group", func():
		var group := {"unit_id": catalog.keys()[0], "team": "hostile", "count": 1}
		draft.groups.append(group)
		add_row(group)
		validate_setup())
	status = text(box, "", 18, Color("73dce0"))
	var actions := HBoxContainer.new()
	box.add_child(actions)
	button(actions, "Back to Title", show_title)
	button(actions, "Rowan · Level 10", show_rowan)
	start_button = button(actions, "Enter Combat Test", func():launch_encounter(true))
	validate_setup()

func add_row(group: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	rows.add_child(row)
	var unit := OptionButton.new()
	unit.custom_minimum_size = Vector2(260, 28)
	unit.fit_to_longest_item=false;unit.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for id in catalog:
		unit.add_item(catalog[id].name)
		unit.set_item_metadata(unit.item_count - 1, id)
		if id == group.unit_id: unit.select(unit.item_count - 1)
	row.add_child(unit)
	unit.item_selected.connect(func(index): group.unit_id = unit.get_item_metadata(index); validate_setup())
	var team := OptionButton.new()
	team.add_item("Friendly")
	team.add_item("Hostile")
	team.select(0 if group.team == "friendly" else 1)
	team.custom_minimum_size.x = 110
	row.add_child(team)
	team.item_selected.connect(func(index): group.team = "friendly" if index == 0 else "hostile"; validate_setup())
	var count := SpinBox.new()
	count.min_value = 1
	count.max_value = Config.MAX_UNITS
	count.value = group.count
	count.custom_minimum_size.x = 80
	row.add_child(count)
	count.value_changed.connect(func(value): group.count = int(value); validate_setup())
	button(row, "Remove", func():
		# Remove this exact row, even when two groups have identical values.
		var index := row.get_index()
		draft.groups.remove_at(index)
		row_controls.remove_at(index)
		rows.remove_child(row)
		row.queue_free()
		validate_setup())
	row_controls.append({"unit": unit, "team": team, "count": count})

func validate_setup() -> void:
	if not is_instance_valid(status) or not is_instance_valid(start_button): return
	var error := Config.validate(draft, catalog)
	var total := 0
	for group in draft.groups: total += group.count
	status.text = error if not error.is_empty() else "%d units ready | maximum %d for this test" % [total, Config.MAX_UNITS]
	start_button.disabled = not error.is_empty()

func start_patrol(saved:Dictionary, encounter:Dictionary):
	var config:=Config.defaults("old-tollhouse")
	config.groups[1].unit_id=encounter.mobId
	config.groups[1].count=int(encounter.count)
	launch_encounter(false,config,saved)

func return_to_walk(saved:Dictionary):
	var units:Array=preview.controller.state.units
	saved.cleared=not units.any(func(u):return u.team=="hostile" and u.hp>0)
	if not saved.cleared:
		saved.cell=saved.previous
		saved.steps-=1
	show_exploration()
	screen.get_node("Walk").resume_walk(saved)

func launch_encounter(environment_setup:bool=false,config:Dictionary={},walk:Dictionary={},modular_units:Dictionary={}) -> void:
	if config.is_empty(): config=draft
	if not Config.validate(config,catalog).is_empty(): return
	session=Config.create_session(config,catalog)
	if walk.has("transfer"):
		session.exploration=walk.transfer.field
		preload("res://gate_rules.gd").initialize(session.exploration)
		session.visual=walk.transfer
	new_screen("encounter","COMBAT SYSTEM TEST")
	for child in screen.get_children(): screen.remove_child(child); child.queue_free()
	var hud := preload("res://combat_hud.gd").new()
	if not walk.is_empty():hud.set_meta("walk",true)
	screen.add_child(hud)
	if walk.has("transfer"):hud.return_requested.connect(finish_transfer.bind(walk.back),CONNECT_ONE_SHOT)
	elif not walk.is_empty():hud.return_requested.connect(return_to_walk.bind(walk))
	else:hud.return_requested.connect(return_from_map_test if editor_test_active else show_title)
	preview=Preview.new()
	preview.combat_started=not environment_setup
	preview.ai_enabled=not "--flow-test" in OS.get_cmdline_user_args()
	hud.world.add_child(preview)
	hud.bind(preview)
	if editor_test_active:hud.return_button.text="Return to Editor"
	preview.modular_units=modular_units
	preview.prepare(session,catalog)
func send_battlefield_click(event: InputEventMouseButton) -> void:
	var hud: Control=screen.get_child(0)
	event.position=get_viewport().get_stretch_transform()*hud.frame.get_global_transform()*event.position
	get_viewport().push_input(event)
func capture_flow_screen(label: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://g003-" + label + ".png")

func flow_test() -> void:
	assert(draft.map_id=="outdoor-field")
	# Rule fixtures explicitly retain their original validation map.
	draft.map_id="validation-field"
	preload("res://movement_test.gd").run()
	preload("res://turn_test.gd").run(catalog)
	preload("res://physical_attack_test.gd").run()
	preload("res://melee_command_test.gd").run(catalog)
	preload("res://ranged_test.gd").run(catalog)
	preload("res://enemy_policy_test.gd").run(catalog)
	assert(Config.validate(JSON.parse_string(JSON.stringify(draft)), catalog).is_empty())
	assert(screen_id == "title")
	await capture_flow_screen("title")
	play_button.pressed.emit()
	assert(screen_id == "setup")
	await capture_flow_screen("setup")
	row_controls[0].count.value = 48
	assert(start_button.disabled)
	row_controls[0].count.value = 3
	assert(draft.groups[0].count == 3)
	start_button.pressed.emit()
	while not preview.ready_for_test: await get_tree().process_frame
	assert(session.units.size() == 5 and preview.actors.size() == 5)
	await capture_flow_screen("encounter")
	var moving_unit: Dictionary = preview.controller.selected()
	var rules = preload("res://movement_rules.gd")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = preview.camera.unproject_position(rules.world(Vector2i(moving_unit.x, moving_unit.y)))
	if DisplayServer.get_name() == "headless":
		preview.controller.select_at(Vector2i(moving_unit.x,moving_unit.y))
		preview.refresh()
	else: send_battlefield_click(click)
	await get_tree().process_frame
	assert(preview.controller.selected_id == moving_unit.id, "Click selection did not reach battlefield")
	var moves: Dictionary = preview.controller.legal_moves()
	var destination: Vector2i
	for reachable in moves.values():
		if reachable.path.size() == 2:
			destination = reachable.p
			break
	var expected_cost: float = moves[rules.key(destination)].cost
	click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = preview.camera.unproject_position(rules.world(destination))
	if DisplayServer.get_name() == "headless": preview.move_selected(destination)
	else: send_battlefield_click(click)
	await get_tree().process_frame
	while preview.controller.busy: await get_tree().process_frame
	assert(Vector2i(moving_unit.x,moving_unit.y) == destination, "Clicked move did not commit")
	assert(is_equal_approx(moving_unit.spent, expected_cost))
	assert(preview.views[moving_unit.id].position.distance_to(rules.world(destination)) < 0.001)
	var before_end: String = preview.controller.selected_id
	for control in screen.find_children("*", "Button", true, false):
		if control.text == "SPACE DONE":
			assert(not control.disabled, "End Turn remained disabled after movement")
			control.pressed.emit()
	assert(preview.controller.selected_id != before_end, "End Turn button did not advance the session")
	var ids := {}
	for unit in session.units:
		assert(not ids.has(unit.id))
		ids[unit.id] = true
	draft.groups[0].count = 4
	assert(session.config.groups[0].count == 3, "Setup edits leaked into active session")
	var old: WeakRef = weakref(preview)
	show_setup()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(old.get_ref() == null, "Encounter scene was retained")
	assert(draft.groups[0].count == 4)
	var bad := draft.duplicate(true)
	bad.groups[0].unit_id = "unknown"
	assert(not Config.validate(bad, catalog).is_empty())
	bad = draft.duplicate(true)
	bad.groups[0].count = 48
	assert(not Config.validate(bad, catalog).is_empty())
	bad = draft.duplicate(true)
	bad.groups[1].team = "friendly"
	assert(not Config.validate(bad, catalog).is_empty())
	for cycle in 3:
		launch_encounter()
		while not preview.ready_for_test: await get_tree().process_frame
		assert(preview.actors.size() == 6)
		show_setup()
		await get_tree().process_frame
	# Native presentation gate: three independent Orcs, one lethal attack.
	draft.groups=[{"unit_id":"orc-warrior","team":"friendly","count":1},{"unit_id":"orc-warrior","team":"hostile","count":2}]
	launch_encounter()
	while not preview.ready_for_test: await get_tree().process_frame
	preload("res://melee_command_test.gd").stage_view(preview)
	var victim: Dictionary=preview.controller.state.units[1]
	var neighbor: Node=preview.views[preview.controller.state.units[2].id]
	neighbor.paused=true
	var neighbor_pose: PackedFloat32Array=neighbor.pose_signature()
	var attack_click := InputEventMouseButton.new()
	attack_click.button_index=MOUSE_BUTTON_LEFT
	attack_click.pressed=true
	attack_click.position=preview.camera.unproject_position(rules.world(Vector2i(victim.x,victim.y)))
	if DisplayServer.get_name()=="headless": preview.attack_selected(victim.id)
	else: send_battlefield_click(attack_click)
	await get_tree().process_frame
	assert(preview.controller.busy,"Attack click did not reach encounter")
	while preview.controller.busy: await get_tree().process_frame
	assert(not victim.alive and preview.views[victim.id].action=="death")
	assert(neighbor.action=="idle" and neighbor.pose_signature()==neighbor_pose,"Neighbor animation changed with death")
	assert(preview.views[preview.controller.state.units[0].id].action=="idle")
	show_setup()
	await get_tree().process_frame
	launch_encounter()
	while not preview.ready_for_test: await get_tree().process_frame
	preload("res://melee_command_test.gd").stage_view(preview)
	preview.attack_selected(preview.controller.state.units[1].id)
	var attacking_scene: WeakRef = weakref(preview)
	show_setup()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(attacking_scene.get_ref()==null,"Attack tween retained old encounter")
	print("MELEE_VIEW_GATE_PASS: target click; lethal impact; independent death; recovery; teardown during windup")
	draft.groups[0].unit_id="wood-elf-archer"
	launch_encounter()
	while not preview.ready_for_test: await get_tree().process_frame
	preload("res://melee_command_test.gd").stage_view(preview)
	var archer_id: String=preview.controller.selected_id
	var bow_target: Dictionary=preview.controller.state.units[1]
	bow_target.x=10
	preview.views[bow_target.id].position=rules.world(Vector2i(10,0))
	preview.refresh()
	var bow_click := InputEventMouseButton.new()
	bow_click.button_index=MOUSE_BUTTON_LEFT; bow_click.pressed=true
	bow_click.position=preview.camera.unproject_position(rules.world(Vector2i(10,0)))
	if DisplayServer.get_name()=="headless": preview.attack_selected(bow_target.id)
	else: send_battlefield_click(bow_click)
	await get_tree().process_frame
	assert(preview.controller.busy and preview.views[archer_id].action=="bow")
	while preview.controller.busy: await get_tree().process_frame
	assert(not bow_target.alive and preview.views[bow_target.id].action=="death")
	assert(preview.controller.selected_id==archer_id and preview.controller.selected().ammo==19)
	assert(preview.views[archer_id].action=="idle")
	show_setup()
	await get_tree().process_frame
	print("RANGED_VIEW_GATE_PASS: actual target click; bow action; projectile completion; independent death; ammunition; retained second shot; cleanup")
	draft.groups=[{"unit_id":"orc-warrior","team":"friendly","count":1},{"unit_id":"orc-warrior","team":"hostile","count":1}]
	launch_encounter()
	while not preview.ready_for_test: await get_tree().process_frame
	preload("res://melee_command_test.gd").stage_view(preview)
	preview.controller.state.units[0].hp=100
	while preview.controller.selected().team!="hostile": preview.controller.end_turn()
	preview.ai.enabled=true
	preview.refresh()
	var hud: Control=screen.get_child(0)
	assert(hud.end_button.disabled,"Manual action allowed during AI turn")
	for frame_index in 600:
		if preview.controller.selected().team=="friendly" and not preview.ai.running: break
		await get_tree().process_frame
	assert(preview.controller.state.units[0].hp<100,"Live AI never attacked")
	assert(preview.controller.selected().team=="friendly" and not preview.controller.busy)
	assert(not hud.end_button.disabled,"Manual actions not restored after AI")
	assert(hud.details.text.contains("HITPOINTS") and hud.results.text.length()>0)
	var previous_camera: Vector3=preview.camera.position
	preview.rotate_view(-1); preview.rotate_view(1)
	assert(preview.camera.position.distance_to(previous_camera)<0.01)
	hud.show_info(true)
	assert(hud.popup.visible and is_instance_valid(hud.inventory_controls))
	var inventory_text := ""
	for entry in hud.inventory_controls.get_children():
		if entry is Label or entry is Button: inventory_text += entry.text
	assert(inventory_text.contains("EQUIPPED") and inventory_text.contains("CHANGE HELD WEAPON"))
	hud.popup.hide()
	preview.ai.enabled=false; preview.refresh()
	var aim_key := InputEventKey.new(); aim_key.keycode=KEY_A; aim_key.pressed=true
	get_viewport().push_input(aim_key)
	assert(preview.aim_only,"Aim keyboard shortcut did not reach HUD")
	get_viewport().push_input(aim_key)
	assert(not preview.aim_only)
	show_setup()
	await get_tree().process_frame
	launch_encounter()
	while not preview.ready_for_test: await get_tree().process_frame
	while preview.controller.selected().team!="hostile": preview.controller.end_turn()
	preview.ai.enabled=true; preview.refresh()
	await get_tree().process_frame
	await get_tree().process_frame
	var ai_scene: WeakRef=weakref(preview)
	show_setup()
	await get_tree().process_frame
	await get_tree().process_frame
	assert(ai_scene.get_ref()==null,"AI controller retained encounter")
	print("AI_UI_GATE_PASS: live enemy action; manual input lock/unlock; unit/results panels; inventory; AI teardown")
	show_title()
	print("FLOW_GATE_PASS G062: title/setup/preview; edited roster; detached session; unique IDs; validation; repeated teardown")
	get_tree().quit()



func show_workshop()	-> void:
	new_screen("workshop", "")
	for child in screen.get_children():child.free()
	var editor:=preload("res://mob_workshop.gd").new()
	screen.add_child(editor)
	editor.closed.connect(show_title)
	editor.activated.connect(func(definition:Dictionary):catalog[definition.id]=definition)
func show_mob_graph() -> void:
	new_screen("mob_graph", "")
	for child in screen.get_children():child.free()
	var editor=load("res://mob_graph_editor.gd").new()
	screen.add_child(editor)
	editor.closed.connect(show_title)
	editor.activated.connect(func(definition:Dictionary):catalog[definition.id]=definition)

func load_workshop_overrides() -> void:
	var library:=ProjectSettings.globalize_path("user://workshop-library")
	if not DirAccess.dir_exists_absolute(library):return
	for id in DirAccess.get_directories_at(library):
		var file:=library.path_join(id).path_join("active.json")
		if not FileAccess.file_exists(file):continue
		var active=JSON.parse_string(FileAccess.get_file_as_string(file))
		if not active is Dictionary or not active.has("manifest"):continue
		var loaded:=preload("res://workshop_assets.gd").open_generation(active.manifest)
		if not loaded.is_empty():catalog[loaded.definition.id]=loaded.definition

func show_map_editor()->void:
	new_screen("map-editor","MAP EDITOR")
	for child in screen.get_children():child.queue_free()
	if not is_instance_valid(map_editor_view):
		map_editor_view=load("res://world_maps/editor.tscn").instantiate()
		map_editor_view.return_requested.connect(show_title)
		map_editor_view.test_combat_requested.connect(test_authored_map)
	add_child(map_editor_view)
	# Leaving the view cancels its workers; resume unfinished work on return.
	if not map_editor_view.pending.is_empty() and not map_editor_view.build_thread:
		map_editor_view.queue_all()
	if map_editor_view.streams.busy and not map_editor_view.streams.thread:
		map_editor_view.streams.request(map_editor_view.streams.desired,map_editor_view.streams.commit)
	if map_editor_view.trails.busy and not map_editor_view.trails.thread:map_editor_view.trails.request()
	map_editor_view.camera.current=true
	DisplayServer.window_set_title("Adventure Party - Map Editor")

func test_authored_map(package:Dictionary)->void:
	if package.has("error"):return
	editor_test_previous_draft=draft.duplicate(true)
	draft=draft.duplicate(true);draft.map_id="authored-field";draft.authored_map=package.field.duplicate(true)
	editor_test_active=true
	launch_encounter()

func return_from_map_test()->void:
	editor_test_active=false;draft=editor_test_previous_draft.duplicate(true)
	show_map_editor()

func _exit_tree():
	if is_instance_valid(map_editor_view) and not map_editor_view.get_parent():map_editor_view.free()

func show_exploration():
	new_screen("exploration","Exploration")
	screen.get_node("MenuPanel").hide()
	var walk=preload("res://tollhouse.gd").new()
	walk.name="Walk"
	screen.add_child(walk)
	walk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	walk.setup(self)

func show_exploration_editor(testing := false, town := false) -> void:
	var box := new_screen("exploration_editor", "EXPLORATION MAP EDITOR")
	var message := text(box, "Opening editor...", 12)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var dist := OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor"):
		dist = OS.get_environment("USERPROFILE").path_join("Tools/GodotJS-development/dist")
	var profile := ProjectSettings.globalize_path("user://exploration-editor-test" if testing else "user://exploration-editor")
	# Give the WebView the exact combat lookups, including the linear float gain.
	DirAccess.make_dir_recursive_absolute(profile)
	preload("res://outdoor_view.gd").meadow_map().get_image().save_png(profile.path_join("meadow.png"))
	var gain:=FileAccess.open(profile.path_join("gain.bin"),FileAccess.WRITE)
	gain.store_buffer(load("res://world_maps/assets/uniform_grass/luminance_gain.res").get_image().get_data())
	gain.close()
	var report := profile.path_join("editor-status.txt")
	if FileAccess.file_exists(report): DirAccess.remove_absolute(report)
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	var transfers:=0
	var battle:=profile.path_join("battle-query")
	if FileAccess.file_exists(battle):DirAccess.remove_absolute(battle)
	var pid := OS.create_process(dist.path_join("exploration-editor/EditorHost.exe"), [str(handle), str(OS.get_process_id()), profile, ("alder-test" if testing else "alder") if town else ("test" if testing else "play")])
	var request := profile.path_join("ground-query")
	var reply := profile.path_join("ground-reply")
	while pid > 0 and OS.is_process_running(pid):
		if FileAccess.file_exists(battle):
			var transfer:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(battle))
			DirAccess.remove_absolute(battle)
			launch_encounter(false,Config.defaults("exploration"),{"transfer":transfer,"back":profile.path_join("battle-return")})
			if testing:
				while not preview.ready_for_test:await get_tree().process_frame
				var field:Dictionary=transfer.field
				var opened:bool=field.doors[0].open
				print("TRANSFER ",opened," ",field.origin," ",field.homes.size()," ",transfer.draws.size()," ",session.units.size()," ",field.blocked.size())
				var occupied:={}
				for unit in session.units:
					var key:="%d,%d"%[unit.x,unit.y]
					if occupied.has(key) or key in field.blocked or not field.domain.has(key):
						get_tree().quit(1)
						return
					occupied[key]=true
				if field.origin==[12.0,8.0]:
					var gate:Dictionary=field.gates[0]
					var hud=screen.get_child(0)
					var ctl=preview.controller
					preview.ai.enabled=false
					var actor:Dictionary=session.units.filter(func(u):return u.x==0 and u.y==0)[0]
					ctl.selected_id=actor.id
					var was_open:bool=gate.open
					hud.update_state()
					if not hud.gate_button.visible or hud.gate_button.disabled:
						push_error("No combat gate button")
						get_tree().quit(1)
						return
					hud.gate_button.pressed.emit()
					var grille=preview.production_view.portcullises[gate.id]
					if grille.multimesh.get_instance_transform(0).origin.y>2.01 or gate.open==was_open or grille.visible==gate.open or (gate.cells[0] in field.blocked)==gate.open:
						push_error("Combat gate failed "+str(gate))
						get_tree().quit(1)
						return
					print("GATE PASS open=",gate.open," cells=",gate.cells)
					await capture_flow_screen("gate-"+str(gate.open))
					hud.return_requested.emit()
					continue
				if opened!=(transfers>0) or field.inside!=(transfers==2) or not is_instance_valid(preview.production_view):
					get_tree().quit(1)
					return
				transfers+=1
				if not transfer.draws.any(func(d):return d.get("fort",false)) or field.homes.is_empty() or session.units.size()!=4 or transfer.draws.is_empty() or field.blocked.is_empty():
					get_tree().quit(1)
					return
				for unit in session.units:print(unit.team," ",unit.x,",",unit.y)
				await capture_flow_screen("transfer-"+("inside" if field.inside else str(opened)))
				screen.get_child(0).return_requested.emit()
		if FileAccess.file_exists(request):
			var payload := FileAccess.get_file_as_string(request)
			DirAccess.remove_absolute(request)
			var answer = get_node("/root/WorkshopLogic").call("ground",payload)
			var output := FileAccess.open(reply+".tmp",FileAccess.WRITE)
			if output:
				output.store_string(str(answer))
				output.close()
				DirAccess.rename_absolute(reply+".tmp",reply)
			if testing: print("GodotJS ground floor bytes ",str(answer).length())
		await get_tree().process_frame
	var result := FileAccess.get_file_as_string(report) if FileAccess.file_exists(report) else "Unable to start the editor. Check the packaged editor and WebView2 runtime."
	if testing:
		print("EXPLORATION EDITOR ", result)
		get_tree().quit(0 if result == "PASS" and (town or transfers==3) else 1)
	elif result == "Returned to title":
		show_title()
	else:
		if not is_instance_valid(message):
			box=new_screen("exploration_editor","EXPLORATION MAP EDITOR")
			message=text(box,result,12)
		message.text = result
		button(box, "Return to title", show_title)

func finish_transfer(back:String):
	var states:={}
	for gate in preview.controller.field.get("gates",[]):states[gate.id]=gate.open
	new_screen("exploration_editor","EXPLORATION MAP EDITOR")
	var file:=FileAccess.open(back+".tmp",FileAccess.WRITE)
	file.store_string(JSON.stringify(states))
	file.flush()
	file.close()
	DirAccess.rename_absolute(back+".tmp",back)

func patrol_test():
	show_exploration()
	var walk=screen.get_node("Walk")
	walk.near_patrol()
	await capture_flow_screen("patrol-walk")
	for action in ["door","forward","forward"]:
		walk.command(action)
		await get_tree().create_timer(.7).timeout
	while not preview.ready_for_test:await get_tree().process_frame
	if session.config.map_id!="old-tollhouse" or session.units.size()!=4:
		get_tree().quit(1)
		return
	await capture_flow_screen("patrol-combat")
	screen.get_child(0).return_requested.emit()
	await get_tree().process_frame
	var back=screen.get_node("Walk")
	if back.cell==Vector2i(3,7) and back.opened.get(Vector2i(3,7),false):print("PATROL PASS ",session.units)
	get_tree().quit()

func show_stormbloom():
	screen.hide()
	screen_id="stormbloom"
	var town=preload("res://storm_city.gd").new()
	town.finished.connect(func():
		town.queue_free()
		show_title()
	)
	add_child(town)

func show_bellwick():
	screen.hide()
	screen_id="bellwick"
	var town=preload("res://bellwick.gd").new()
	town.finished.connect(func():
		town.queue_free()
		show_title()
	)
	add_child(town)
