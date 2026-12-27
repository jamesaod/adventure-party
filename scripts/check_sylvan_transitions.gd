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
	var cape=c.parts.SylvanCloak
	c.set_process(false)
	c.player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for sex in 2:
		c.switch_body(sex)
		c.equip("Sylvan")
		for a in [1,2,4,1,3,0,5]:
			c.play(a,0.12)
			for i in 18:
				c.player.advance(.02)
				c._process(.02)
				if i==0 and a!=1:assert(not cape.replaying)
			print("POSE ",sex," ",a," cached ",cape.replaying)
			if a==5:
				c.player.seek(c.player.current_animation_length*.92,true)
				c._process(.02)
				print("SETTLE ",not cape.replaying)
		c.play(2,0.)
		for i in 20:
			c.player.advance(.02)
			c._process(.02)
		c.actor.rotation.y+=.9
		c._process(.02)
		print("TURN ",not cape.replaying)
		for i in 20:
			c.player.advance(.02)
			c._process(.02)
		print("RETURN ",cape.replaying)
		for frame in 30:
			if frame%5!=0:c.actor.position.x+=.016
			c._process(1./75.)
		print("FIXED TICK ",cape.replaying)
		for frame in 6:c._process(1./75.)
		print("STOP ",not cape.replaying)
		for frame in 16:c._process(1./75.)
		c.weight_slider.value=3.
		c._process(.02)
		print("WEIGHT ",not cape.replaying)
		c.weight_slider.value=2.
		c._process(.02)
		print("RESET ",cape.replaying)
	quit()
