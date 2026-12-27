extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	for btn in app.screen.find_children("*","Button",true,false):
		if btn.text=="Character Creator":btn.pressed.emit()
	await process_frame
	var c=app.screen.get_child(-1)
	if not "camera" in c:
		quit(1)
		return
	var vp=c.camera.get_viewport()
	var d=OS.get_cmdline_user_args()[-1]
	for sex in [0,1]:
		c.switch_body(sex)
		c.equip("Sylvan")
		c.frame("Front")
		c.set_process(false)
		c.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for mode in [0,1]:
			for action in [2,4]:
				var cape=c.parts.SylvanCloak
				cape.set_meta("force_live",mode==0)
				cape.last=Vector3.ZERO
				cape.prior_clip=""
				cape.held_live=0.
				cape.live_count=0
				cape.replay_count=0
				var total=0
				var N=40 if action==2 else 28
				c.play(action,0.)
				c.reset_lock_motion()
				for f in range(-N,2*N):
					c.actor.rotation.y=0.
					var y=1.04
					c.camera.position=Vector3(0,y,4.4).rotated(Vector3.UP,PI+.83 if f<N else PI*.5)
					c.camera.look_at(Vector3(0,y,0))
					c.player.seek(posmod(f,N)*c.player.current_animation_length/N,true)
					var stamp=Time.get_ticks_usec()
					c._process(c.player.current_animation_length/N)
					if f<0:continue
					total+=Time.get_ticks_usec()-stamp
					if f==0:
						var cloth=c.parts.SylvanCloak.mesh
						var arr=cloth.surface_get_arrays(cloth.get_surface_count()-1)
						var pts=arr[Mesh.ARRAY_VERTEX]
						var n=int(pts.size()/2)
						var error=0.
						for i in n:error=maxf(error,absf(pts[i].distance_to(pts[i+n])-.02))
						print("SHELL ",n," thickness error ",error," triangles ",arr[Mesh.ARRAY_INDEX].size()/3)
					await RenderingServer.frame_post_draw
					var im=vp.get_texture().get_image()
					var h=im.get_height()
					im.get_region(Rect2((im.get_width()-h)/2,0,h,h)).save_png(d+"/compare%d%d%d_%d.png"%[mode,sex,action,f])
				print("CAPTURE ",mode," live ",cape.live_count," baked ",cape.replay_count," ms ",total*.001/(2*N)," sex ",sex," ",action," ",c.current," ",c.cut)
	quit()
