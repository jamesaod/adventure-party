extends SceneTree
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
		for wizard in [false,true]:
			c.equip("Wizard" if wizard else "Rowan")
			if not wizard:c.choose(c.spec.slots.Cape.find("Mantle"),"Cape")
			var cape=c.parts.ArcaneMantle if wizard else c.travel_cloak
			var kind="wizard" if wizard else "standard"
			c.parts.SylvanCloak.set_meta("force_live",true)
			var robe=c.long_cloth
			print("FIT ",sex," ",kind," ",c.gear)
			for action in [2,4,1,3,0,5]:
				c.play(action,0.)
				c.player.advance(0.)
				var duration=c.player.current_animation_length
				var count=clampi(ceili(duration*48.),24,72)
				var death=action==5
				var dt=duration/(count-1 if death else count)
				var gate=c.travel_cloak
				var err=0.
				var used=0
				var samples=0
				var refs=[]
				cape.last=Vector3.ZERO
				robe.springs.clear()
				var full=action in [2,4]
				for f in range(-count if full else 0,count if full else 1):
					c.player.seek(posmod(f,count)*dt,true)
					c.parts.SylvanCloak.set_meta("force_live",true)
					c._process(dt)
					if f<0:continue
					var objs=[cape,robe.cloth] if wizard else [cape]
					var reference=[]
					for obj in objs:reference.append(obj.mesh)
					refs.append(reference)
				var objs=[cape,robe.cloth] if wizard else [cape]
				for f in refs.size():
					var reference=refs[f]
					c.player.seek(f*dt,true)
					gate.prior_clip=""
					gate.held_live=0.
					c.parts.SylvanCloak.set_meta("force_live",false)
					var stamp=Time.get_ticks_usec()
					c._process(dt)
					used+=Time.get_ticks_usec()-stamp
					if c.wardrobe_cycles.active.is_empty():print("MISS ",sex,kind,action);quit(4);return
					for j in objs.size():
						var m=reference[j]
						for i in m.get_surface_count():
							var a=m.surface_get_arrays(i)[0]
							var b=objs[j].mesh.surface_get_arrays(i)[0]
							for k in range(0,a.size(),13):err=maxf(err,a[k].distance_to(b[k]))
					samples+=1
					if f%10==0:await process_frame
				print("VERIFY ",sex," ",kind," ",action," ",samples," ms ",used*.001/samples," max ",err)
	quit()
