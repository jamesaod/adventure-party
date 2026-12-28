extends SceneTree
func _initialize():go.call_deferred()
func go():
	create_timer(45).timeout.connect(func():
		push_error("Character assembly timeout")
		quit(2)
	)
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	var failures=[]
	if not c.has_method("character_profile"):
		push_error("Character creator failed to initialize")
		quit(2)
		return
	var staging=c.actor.get_parent()
	for sex in 2:
		c.switch_body(sex)
		c.pick_face(4 if sex else 8)
		c.equip("Sylvan")
		c.select_cut(15 if sex else 22)
		await process_frame
		var data=c.character_profile()
		var legacy=JSON.parse_string(JSON.stringify(data))
		legacy.erase("profile_version")
		c.equip("Base")
		if not c.apply_character_profile(legacy) or c.gear!=data.gear or c.cut!=data.cut or c.body_select.selected!=sex:failures.append(["legacy",sex,data.body])
		if not c.apply_character_profile(JSON.parse_string(JSON.stringify(data))):failures.append("current")
		var bad=data.duplicate(true)
		bad.gear.Torso="invalid"
		if c.apply_character_profile(bad) or c.gear!=data.gear:failures.append("unknown item")
		bad=data.duplicate(true)
		bad.profile_version=999
		if c.apply_character_profile(bad):failures.append("future version")
		await process_frame
		var unit=Node3D.new()
		root.add_child(unit)
		var model=preload("res://creator/character_assembly.gd").build(c,staging,unit)
		if not model:
			quit(2)
			return
		var ap=model.get_node("Idle")
		ap.active=true
		for clip in ["Stand","Walk","Run"]:
			ap.play(clip)
			ap.advance(.15)
			if ap.current_animation_position<=0:failures.append(clip)
		if not model.find_child("ElfCape",true,false):failures.append("missing cloak")
		await RenderingServer.frame_post_draw
		unit.queue_free()
		await process_frame
		c.equip("Base")
		if data.gear.Torso!="SylvanTunic":failures.append("shared gear")
	await RenderingServer.frame_post_draw
	print("ASSEMBLY failures ",failures)
	quit(int(not failures.is_empty()))
