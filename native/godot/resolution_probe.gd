extends SceneTree
func _initialize() -> void: call_deferred("probe")
func probe() -> void:
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.launch_encounter()
	while not app.preview.ready_for_test: await process_frame
	app.preview.ai.enabled=false
	while app.preview.controller.busy: await process_frame
	for size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=size
		for frame in 4: await process_frame
		var hud=app.screen.get_child(0)
		var density := root.get_stretch_transform().get_scale()
		var expected: Vector2i=Vector2i((hud.battlefield_area.size*density).round())
		assert(hud.world.size==expected,"Battlefield is being upscaled from fewer pixels")
		assert((hud.frame.size*hud.frame.scale).distance_to(hud.battlefield_area.size)<1,"Resolution correction changed UI footprint")
		var unit: Dictionary=app.preview.controller.selected()
		var destination: Vector2i
		for route in app.preview.controller.legal_moves().values():
			if route.path.size()==2: destination=route.p; break
		var click := InputEventMouseButton.new(); click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
		click.position=app.preview.camera.unproject_position(preload("res://movement_rules.gd").world(destination))
		app.send_battlefield_click(click)
		await process_frame
		while app.preview.controller.busy: await process_frame
		assert(Vector2i(unit.x,unit.y)==destination,"Scaled window click missed destination")
		print("RESOLUTION_GATE ",JSON.stringify({"window":str(root.size),"render":str(hud.world.size),"expected":str(expected),"click":true}))
	app.preview.camera.size=10
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://g009-closeup.png")
	quit()
