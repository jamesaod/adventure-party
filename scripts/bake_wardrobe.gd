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
				var bank={"version":1,"clip":str(c.player.assigned_animation),"duration":duration,"zones":c.zones[sex].duplicate(),"frames":[],"layout":[],"boots":c.gear.Boots}
				cape.last=Vector3.ZERO
				robe.springs.clear()
				for f in range(0 if death else -count,count):
					c.player.seek(posmod(f,count)*dt,true)
					c._process(dt)
					if f%20==0:await process_frame
					if f<0:continue
					var frame=[]
					var mats=[cape.wool,cape.gold,robe.linen,robe.border,robe.belt,robe.trim]
					for obj in ([cape,robe.cloth] if wizard else [cape]):
						var sample=[]
						var layout=[]
						for i in obj.mesh.get_surface_count():
							var a=obj.mesh.surface_get_arrays(i)
							var id=mats.find(obj.mesh.surface_get_material(i))
							if id<0:print("UNKNOWN MATERIAL ",i);quit(2);return
							sample.append([a[0],a[1]])
							a[0]=null
							a[1]=null
							layout.append([a,id])
							if f>0 and bank.frames[0][frame.size()][i][0].size()!=sample[i][0].size():
								print("VARIABLE TOPOLOGY ",kind,action,i);quit(3);return
						if f==0:bank.layout.append(layout)
						frame.append(sample)
					if wizard:frame.append(robe.skirt.duplicate())
					bank.frames.append(frame)
				var file=FileAccess.open_compressed(dir.path_join("%s_%d_%d.bin"%[kind,sex,action]),FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
				if not file:quit(2);return
				file.store_var(bank)
				file.close()
				print("BAKED ",kind," ",sex," ",action," ",count," ",bank.clip)
	quit()
