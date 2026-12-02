extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var app=load("res://app.tscn").instantiate(); root.add_child(app)
	await process_frame
	app.draft.map_id="old-tollhouse"
	app.launch_encounter()
	app.preview.ai_enabled=false
	while not app.preview.ready_for_test: await process_frame
	app.preview.ai.enabled=false
	var view=app.preview; var session=view.controller
	assert(session.field.id=="old-tollhouse" and view.production_view!=null)
	for unit in session.state.units:
		assert(view.views.has(unit.id))
		assert(view.views[unit.id].visible==(unit.team=="friendly" or session.party_sees(Vector2i(unit.x,unit.y))))
	# A hidden unit must not become an attack target or an AI target.
	var actor: Dictionary=session.selected()
	var target: Dictionary=session.state.units.filter(func(u): return u.team!=actor.team)[0]
	var saved:=Vector2i(target.x,target.y); var hidden:=false
	for cell in preload("res://production_map.gd").cells(session.field):
		if preload("res://movement_rules.gd").key(cell) in session.field.blocked: continue
		target.x=cell.x; target.y=cell.y
		if not session.sees(actor,target):
			assert(not session.attack_legal(actor,target)); hidden=true; break
	assert(hidden)
	target.x=saved.x; target.y=saved.y
	var destination: Vector2i
	for route in session.legal_moves().values():
		if route.path.size()==2: destination=route.p; break
	await view.move_selected(destination)
	assert(not session.busy and Vector2i(actor.x,actor.y)==destination)
	assert(view.views[actor.id].position.distance_to(preload("res://movement_rules.gd").world(destination))<0.001)
	view.rotate_view(1); view.rotate_view(-1)
	for frame in 3: await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://g010-tollhouse.png")
	app.show_setup()
	await process_frame
	assert(not is_instance_valid(view))
	print("PRODUCTION_MAP_VIEW_GATE_PASS: live deployment, hidden-target rejection, animated move, rotation and teardown")
	quit()
