extends SceneTree
# Run with scripts/run-godot.mjs script <absolute script> <source creator directory>.
func _initialize():
	bake.call_deferred()

func bake():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	c.set_process(false)
	c.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var dir=OS.get_cmdline_user_args()[0]
	for sex in 2:
		c.switch_body(sex)
		c.equip("Sylvan")
		var cape=c.parts.SylvanCloak
		cape.set_meta("force_live",true)
		for action in [2,4,1,3,0,5]:
			c.play(action,0.)
			c.player.advance(0.)
			var duration=c.player.current_animation_length
			var count=clampi(ceili(duration*48.),24,72)
			var death=action==5
			var dt=duration/(count-1 if death else count)
			var bank={"version":1,"clip":str(c.player.assigned_animation),"duration":duration,"zones":c.zones[sex].duplicate(),"frames":[],"layout":[]}
			cape.last=Vector3.ZERO
			cape.old_velocity=Vector3.ZERO
			cape.turn_arc=0.
			cape.lag=Vector2.ZERO
			cape.reversal=0.
			for f in range(0 if death else -count,count):
				c.player.seek(posmod(f,count)*dt,true)
				c._process(dt)
				if f%12==0:await process_frame
				if f<0:continue
				var frame=[cape.hair_contact.duplicate()]
				for i in cape.mesh.get_surface_count():
					var a=cape.mesh.surface_get_arrays(i)
					frame.append([a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_NORMAL]])
					if f==0:
						a[Mesh.ARRAY_VERTEX]=null
						a[Mesh.ARRAY_NORMAL]=null
						var mat=cape.mesh.surface_get_material(i)
						bank.layout.append([a,0 if mat==cape.wool else (1 if mat==cape.gold else 2)])
				bank.frames.append(frame)
			var file=FileAccess.open_compressed(dir.path_join("sylvan_%d_%d.bin"%[sex,action]),FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
			if not file:quit(2);return
			file.store_var(bank)
			file.close()
			print("BAKED ",sex," ",action," ",count," ",bank.clip," ",duration," ",bank.zones)
	quit()
