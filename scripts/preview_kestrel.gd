extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	c.switch_body(0)
	c.reset_zones()
	c.equip("Base")
	c.choose(1,"Hair")
	c.choose(c.spec.slots.Torso.find("SylvanTunic"),"Torso")
	c.choose(0,"Boots")
	c.choose(1,"Armor")
	c.apply_zones()
	c.show_page("Equipment")
	c.frame("Front")
	c.actor.rotation.y=.435
	c.camera.position=Vector3(0,1.16,1.73)
	c.camera.rotation=Vector3.ZERO
	c.play(1,0.)
	if "--smoke" in OS.get_cmdline_user_args():
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		var ok=c.pages.Equipment.visible and c.parts.Kestrel.visible and c.parts.SylvanTunic.visible and c.player.is_playing()
		print("KESTREL PREVIEW ",ok)
		var img=root.get_texture().get_image()
		img.resize(935,550,Image.INTERPOLATE_LANCZOS)
		img.save_png(OS.get_environment("KESTREL")+"/creator.png")
		quit(0 if ok else 1)
