extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var Field=load("res://outdoor_field.gd"); var field: Dictionary=Field.load_field()
	assert(field.cells.size()==2640)
	assert(field.source_trees.size()==40 and field.trees.size()==ceili(field.tree_evaluation.before_thinning*.5))
	for site in field.trees:assert(site.species in (Field.Forest.PACK_SPECIES if Field.USE_COAN_TREES else Field.SPEEDTREE_SPECIES))
	assert(field.hex_bounds.minX== -41 and field.hex_bounds.maxX==40 and field.hex_bounds.minY== -31 and field.hex_bounds.maxY==29)
	assert(absf(float(field.tree_scale_per_hex)-0.18*240.0/210.0/64.0)<0.00000001)
	for probe in field.probes:
		var actual: Vector2=Field.sample(probe.x,probe.z)
		assert(absf(actual.x-probe.depth)<0.00001 and absf(actual.y-probe.water)<0.00001)
		assert(absf(Field.elevation(probe.x,probe.z)-probe.ground*preload("res://render_scale.gd").AUTHORED_TO_WORLD)<0.00001)
	var app=load("res://app.tscn").instantiate(); root.add_child(app); await process_frame
	assert(app.draft.map_id=="outdoor-field"); var started:=Time.get_ticks_msec(); app.launch_encounter(); app.preview.ai_enabled=false
	while not app.preview.ready_for_test: await process_frame
	app.preview.ai.enabled=false
	app.preview.set_process_unhandled_input(false)
	app.screen.get_child(0).set_process_input(false)
	var setup_ms:=Time.get_ticks_msec()-started
	var replay: Dictionary=field.duplicate(true)
	Field.place_trees(replay,app.preview.controller.state.units,8276)
	assert(JSON.stringify(replay.trees)==JSON.stringify(app.preview.controller.field.trees))
	var outdoor=app.preview.get_children().filter(func(node): return node.get_script()==load("res://outdoor_view.gd"))[0]
	assert(outdoor.get_node("Trees").get_child_count()==app.preview.controller.field.trees.size() and outdoor.get_node("Grass").get_child_count()>0)
	var expected_scale: float=preload("res://treegen_forest.gd").WORLD_SCALE if outdoor.treegen_test_enabled else float(field.tree_scale_per_hex)*1.5*outdoor.TREE_PRESENTATION_SCALE
	var variants: Dictionary={}
	for tree in outdoor.get_node("Trees").get_children():
		assert(is_equal_approx(tree.scale.x,expected_scale))
		if outdoor.treegen_test_enabled:
			var asset: String=tree.get_meta("tree_asset")
			assert(asset.begins_with("res://treegen_test/") or asset.begins_with("res://treegen_pack/"))
			variants[asset]=true
	if outdoor.treegen_test_enabled:assert(variants.size()>=7 and variants.size()<=11)
	var count:=0
	for chunk in outdoor.get_node("Grass").get_children():
		count+=chunk.multimesh.instance_count
		assert(chunk.multimesh.use_custom_data)
		var style: Color=chunk.multimesh.get_instance_custom_data(0)
		assert(style.r>=0 and style.r<=1 and style.g>=0 and style.g<=1)
	assert(count==field.grass_count)
	for tree in app.preview.controller.field.trees:
		var cell:=Vector2i(int(tree.cell[0]),int(tree.cell[1]))
		for unit in app.preview.controller.state.units: assert(preload("res://movement_rules.gd").distance(cell,Vector2i(unit.x,unit.y))>=3)
		assert(preload("res://movement_rules.gd").blocked(app.preview.controller.field,[],{"id":"test"},cell-Vector2i(1,0),cell))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var stages: Array=[]
	for stage in [[],["Water"],["Water","Grass"],["Water","Grass","Trees"]]:
		for name in ["Water","Grass","Trees"]: outdoor.get_node(name).visible=name in stage
		for frame in 45:
			await process_frame
			if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
		var samples: Array[float]=[]; var last:=Time.get_ticks_usec()
		for frame in 120:
			await process_frame
			if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec(); samples.append((now-last)/1000.0); last=now
		samples.sort()
		if DisplayServer.get_name()!="headless" and stage.is_empty(): root.get_texture().get_image().save_png("user://g011-ground-only.png")
		stages.append({"layers":stage,"median_frame_ms":samples[60],"p95_frame_ms":samples[114],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)})
	var result: Dictionary={"grass_count":count,"tree_count":app.preview.controller.field.trees.size(),"setup_ms":setup_ms,"stages":stages,"note":"Uncapped whole-frame intervals, fixed camera; not isolated GPU timings or browser parity."}
	var file:=FileAccess.open("user://g011-outdoor-performance.json",FileAccess.WRITE); file.store_string(JSON.stringify(result,"  ")); file.close()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://g011-outdoor.png")
	app.show_setup(); await process_frame
	print("OUTDOOR_GATE_PASS: 81 source depth probes, original vegetation, staged frame measurements, teardown ",JSON.stringify(result))
	quit()
