extends SceneTree

var failures=[]
var c
func expect(ok,label):
	if not ok:
		failures.append(label)
		push_error(str(label))
func _initialize():go.call_deferred()
func go():
	create_timer(105).timeout.connect(func():quit(2))
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	c=app.screen.get_child(-1)
	c.switch_body(0)
	c.equip("Base")
	c.pick_face(4)
	c.show_page("Body")
	c.reset_zones()
	await process_frame
	await process_frame
	expect(c.female.controls.size()==22,"slider count")
	expect(c.female.page.visible and not c.male_page.visible,"female page")
	var baseline=c.character_profile()
	var zero=c.female.offsets.duplicate()
	var base_scale=c.actor.scale
	var worst=0
	for key in c.female.controls:
		var slider=c.female.controls[key][0]
		for endpoint in [slider.min_value,slider.max_value]:
			if not endpoint:continue
			slider.value=endpoint
			var start=Time.get_ticks_usec()
			c.apply_zones()
			var took=Time.get_ticks_usec()-start
			worst=maxi(worst,took)
			expect(c.zones[0][key]==endpoint,key+" value")
			if key=="Overall Height":expect(absf(c.actor.scale.x/base_scale.x-1.-.001*endpoint)<.0001,key)
			else:
				expect(c.female.offsets!=zero,key+" no effect")
				if key in ["Leg Length","Torso Length"]:expect(base_scale.is_equal_approx(c.actor.scale),key+" scale")
			print("MORPH ",key," ",endpoint," ",took/1000.," ms")
			slider.value=0
	c.apply_zones()
	expect(zero==c.female.offsets,"reset drift")
	for key in c.female.controls:
		c.change_zone(45,key)
	c.apply_zones()
	var saved=c.character_profile()
	var expected=c.female.offsets.duplicate()
	var path=OS.get_cmdline_user_args()[0].path_join("FemaleMorphTest.json") if OS.get_cmdline_user_args().size()>0 else "user://FemaleMorphTest.json"
	c.save_character(path)
	var encoded=FileAccess.get_file_as_string(path)
	expect(JSON.parse_string(encoded)!=null,"saved JSON")
	c.switch_body(1)
	c.set_profile(3)
	c.apply_zones()
	expect(c.male_page.visible and not c.female.page.visible,"male page")
	expect(not c.shoulder_width.adjustments.is_empty(),"male preset rig")
	c.reset_zones()
	c.apply_zones()
	expect(c.shoulder_width.adjustments.is_empty(),"neutral male skeleton")
	expect(c.apply_character_profile(JSON.parse_string(encoded)),"round trip")
	c.apply_zones()
	expect(expected==c.female.offsets,"morph changes after load")
	for preset in c.PROFILES.size():
		c.set_profile(preset)
		expect(c.zones[0].preset==preset,"preset")
	c.reset_zones()
	c.load_character(path)
	c.apply_zones()
	expect(expected==c.female.offsets,"load from disk")
	var old=baseline.duplicate(true)
	old.zones[0]={"Bust":41,"Shoulders":32,"Calves":18,"height_in":64}
	expect(c.apply_character_profile(old),"old profile")
	expect(c.zones[0]["Bust"]==41 and c.zones[0]["Calf Size"]==18 and c.zones[0]["Shoulder Width"]==32,"migration")
	c.apply_character_profile(saved)
	for outfit in ["Base","Sylvan","Leather","Kestrel","MailGambeson","BrassMail","Ashscale","ScaleMail","Base"]:
		if outfit in c.mail.LABELS:c.equip_mail(outfit)
		elif outfit=="Kestrel":
			c.equip("Base")
			c.choose(c.spec.slots.Armor.find("Kestrel"),"Armor")
		else:c.equip(outfit)
		await process_frame
		await process_frame
		print("OUTFIT ",outfit," ",c.gear)
		for clip in [0,1,2,4]:
			c.play(clip,0)
			c.player.advance(.2)
			await process_frame
			for item in c.actor.find_children("*","MeshInstance3D",true,false):
				if not item.visible or not item.mesh:continue
				expect(item.get_aabb().is_finite(),item.name)
		if outfit=="Base":
			for id in c.female.PARTS:
				var m=c.parts[id].mesh
				for i in m.get_surface_count():
					var data=m.surface_get_arrays(i)
					var weights=data[Mesh.ARRAY_WEIGHTS]
					var bones=data[Mesh.ARRAY_BONES]
					for j in range(0,weights.size(),4):
						if absf(weights[j]+weights[j+1]+weights[j+2]+weights[j+3]-1.)>.001:
							expect(false,id+" weights")
							break
						if maxi(maxi(bones[j],bones[j+1]),maxi(bones[j+2],bones[j+3]))>=c.parts[id].skin.get_bind_count():
							expect(false,id+" joint")
							break
	var unit=Node3D.new()
	root.add_child(unit)
	var model=load("res://creator/character_assembly.gd").build(c,c.actor.get_parent(),unit)
	expect(model!=null,"assembly")
	if model:
		var ap=model.get_node("Idle")
		ap.active=true
		for clip in ["Stand","Walk","Run"]:
			ap.play(clip)
			ap.advance(.2)
			await process_frame
			expect(ap.current_animation_position>0,clip)
	unit.queue_free()
	c.reset_zones()
	c.apply_zones()
	await process_frame
	await process_frame
	expect(c.female.offsets==zero,"return to neutral")
	print("FEMALE_MORPHS checked ",c.female.controls.size()," controls, max base edit us ",worst," failures ",failures)
	quit(int(not failures.is_empty()))
