extends SceneTree
func _initialize() -> void: call_deferred("run")
func settle() -> void:
	for i in 8: await process_frame
func run() -> void:
	var app=load("res://app.tscn").instantiate(); root.add_child(app); await process_frame
	app.launch_encounter(); app.preview.ai_enabled=false
	while not app.preview.ready_for_test: await process_frame
	app.preview.ai.enabled=false
	var hud=app.screen.get_child(0)
	for window_size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=window_size; await settle()
		var area: Rect2=hud.battlefield_area.get_global_rect()
		for aiming in [true,false,true,false]:
			app.preview.aim_only=aiming; hud.update_state()
			hud.results.text="VERY LONG COMBAT RESULT ".repeat(60)
			hud.stats.text="FPS 144 | DRAW CALLS 1234 | OBJECTS 12345"
			await settle()
			assert(hud.battlefield_area.get_global_rect().is_equal_approx(area),"Dynamic text resized battlefield")
			for button in hud.command_bar.get_children():
				assert(hud.get_global_rect().encloses(button.get_global_rect()),"Command clipped: "+str(button))
		var time_label=hud.find_child("TimeLabel",true,false)
		assert(time_label.get_line_count()==1,"Time label wrapped")
		assert(time_label.size.x>=100,"Time label squeezed")
		var summary=hud.find_child("UnitSummary",true,false)
		var scroll=hud.find_child("EnvironmentScroll",true,false)
		var summary_rect: Rect2=summary.get_global_rect()
		scroll.scroll_vertical=9999; await settle()
		assert(summary.get_global_rect().is_equal_approx(summary_rect),"Unit panel moved with environment scroll")
		assert(hud.get_global_rect().encloses(summary_rect),"Unit panel clipped")
		scroll.scroll_vertical=0
		print("HUD_LAYOUT_SIZE_PASS ",window_size)
	print("HUD_LAYOUT_GATE_PASS: all commands visible; stable battlefield across aim and long results")
	quit()
