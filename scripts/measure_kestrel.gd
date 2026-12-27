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
	for sex in [0,1]:
		c.switch_body(sex)
		c.reset_zones()
		c.equip("Base")
		c.choose(0,"Legs")
		c.choose(1,"Hair")
		c.play(1,0.)
		c.player.advance(0.)
		c.frame("Front")
		c.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		c.camera.size=.85
		c.camera.position=Vector3(0,1.115+sex*.1,3)
		c.camera.rotation=Vector3.ZERO
		print("CAM ",vp.size," ",c.gear," ",c.actor.scale)
		for id in ["BaseLegs","BaseTorso","Torso","Blouse","BasicTunic","SylvanTunic","FieldBlouse","BriarTop"]:
			if sex and id in ["Blouse","FieldBlouse","BriarTop"]:continue
			var slot="Legs" if id=="BaseLegs" else "Torso"
			c.choose(c.spec.slots[slot].find(id),slot)
			c.apply_zones()
			var m=c.parts[id]
			var sk=m.get_parent()
			var names=[]
			for k in m.skin.get_bind_count():
				var name=m.skin.get_bind_name(k)
				names.append(str(name if name!="" else sk.get_bone_name(m.skin.get_bind_bone(k))))
			var data=[]
			for j in m.mesh.get_surface_count():
				var a=m.mesh.surface_get_arrays(j)
				data.append([m.mesh.surface_get_material(j).resource_name,a[0].to_byte_array().to_float32_array(),a[Mesh.ARRAY_BONES],a[Mesh.ARRAY_WEIGHTS],a[12]])
			var f=FileAccess.open(d+"/"+str(sex)+id+".json",FileAccess.WRITE)
			f.store_string(JSON.stringify([names,data]))
			f.close()
			if id in ["BasicTunic","Blouse","BaseTorso"]:
				for k in 4:
					c.actor.rotation.y=PI*.5*k
					await process_frame
					await RenderingServer.frame_post_draw
					vp.get_texture().get_image().save_png(d+"/stand%d%s%d.png"%[sex,id,k])
		print("EXPORTED ",sex)
	quit()

