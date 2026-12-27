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
	var vp=c.camera.get_viewport()
	var d=OS.get_environment("KESTREL")
	c.set_process(false)
	c.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	vp.get_parent().stretch=false
	vp.size=Vector2i(752,960)
	var errors=[]
	c.switch_body(0)
	c.reset_zones()
	c.equip("Base")
	c.choose(1,"Hair")
	c.frame("Front")
	c.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	c.camera.size=1.1
	c.camera.position=Vector3(0,1.10,3)
	c.camera.rotation=Vector3.ZERO
	c.apply_zones()
	var jersey=c.parts.BaseTorso.get_surface_override_material(1)
	var original=c.parts.BaseTorso.mesh.surface_get_arrays(1)[Mesh.ARRAY_INDEX].size()
	var sample
	for id in ["BaseTorso","SylvanTunic","BasicTunic","Blouse"]:
		c.actor.rotation.y=0.
		c.choose(c.spec.slots.Torso.find(id),"Torso")
		c.choose(1,"Armor")
		c.apply_zones()
		if id=="SylvanTunic":
			sample=c.character_profile()
			if c.parts[id].get_surface_override_material(3)!=c.invisible_trim:errors.append("belt")
		if id=="BaseTorso":
			if c.parts[id].get_surface_override_material(1)==jersey or c.parts[id].mesh.surface_get_arrays(1)[Mesh.ARRAY_INDEX].size()>=original:errors.append("base")
		var sheet=Image.create(4*218,6*278,false,Image.FORMAT_RGB8)
		for act in [1,2,3,4,0,5]:
			c.camera.size=1.1 if act!=5 else 2.
			c.camera.position.y=1.10 if act!=5 else .79
			c.play(act,0.)
			c.player.seek(0.,true)
			await process_frame
			c.reset_lock_motion()
			c._process(.016)
			await process_frame
			c.reset_lock_motion()
			var dt=c.player.current_animation_length/16.
			for f in 16:
				var ticks=maxi(1,ceili(dt*60.))
				for tick in ticks:
					c.player.seek(maxf(0.,dt*(f-1.+(tick+1.)/ticks)),true)
					c._process(dt/ticks)
				if not c.parts.Kestrel.visible or not c.parts[id].visible or not c.player.current_animation:errors.append(id)
				if f not in [1,5,9,13]:continue
				var col=int(f/4)
				c.actor.rotation.y=deg_to_rad([0,55,-96,155][col])
				await process_frame
				await RenderingServer.frame_post_draw
				var img=vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				img.resize(218,278,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(img,Rect2i(0,0,218,278),Vector2i(col*218,[1,2,3,4,0,5].find(act)*278))
		sheet.save_png(d+"/Steps-"+id+".png")
		c.choose(0,"Armor")
		c.apply_zones()
		if c.gear.Torso!=id or c.parts.Kestrel.visible or c.covered_trim.size():errors.append("remove "+id)
		if id=="BaseTorso" and (c.parts[id].get_surface_override_material(1)!=jersey or c.parts[id].mesh.surface_get_arrays(1)[Mesh.ARRAY_INDEX].size()!=original):errors.append("restore")
		if id=="SylvanTunic" and c.parts[id].get_surface_override_material(3)==c.invisible_trim:errors.append("restore belt")
		print("Reviewed ",id)
	c.play(1,0.)
	c.apply_character_profile(sample)
	if c.gear.Armor!="Kestrel" or c.gear.Torso!="SylvanTunic":errors.append("profile")
	c.switch_body(1)
	if c.gear.Armor or c.parts.Kestrel.visible or not c.choices.Armor.disabled:errors.append("male switch")
	c.choose(1,"Armor")
	if c.gear.Armor or c.parts.Kestrel.visible:errors.append("male equip")
	var legacy=c.character_profile()
	legacy.gear.Armor="Kestrel"
	if not c.apply_character_profile(legacy) or c.gear.Armor or c.parts.Kestrel.visible:errors.append("male load")
	c.switch_body(0)
	if c.choices.Armor.disabled or c.choices.Armor.is_item_disabled(1):errors.append("female enable")
	c.choose(1,"Armor")
	for id in ["BaseTorso","SylvanTunic","Blouse","BasicTunic"]:
		c.choose(c.spec.slots.Torso.find(id),"Torso")
		c.apply_zones()
		if c.gear.Armor!="Kestrel" or c.gear.Torso!=id:errors.append("switch "+id)
	print("KESTREL REVIEW ",errors)
	quit(0 if errors.is_empty() else 1)
