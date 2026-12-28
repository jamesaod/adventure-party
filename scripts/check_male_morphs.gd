extends SceneTree
var failures=[]
func expect(ok,label):
	if not ok:
		failures.append(label)
		push_error(str(label))
func rest(c,inspect=false):
	var points=PackedVector3Array()
	for key in c.MaleBody.PARTS:
		var item=c.parts[key]
		var mesh=item.mesh
		for s in mesh.get_surface_count():
			var a=mesh.surface_get_arrays(s)
			points.append_array(a[0])
			if inspect:
				var w=a[Mesh.ARRAY_WEIGHTS]
				var b=a[Mesh.ARRAY_BONES]
				for j in range(0,w.size(),4):
					if absf(w[j]+w[j+1]+w[j+2]+w[j+3]-1.)>.001 or maxi(maxi(b[j],b[j+1]),maxi(b[j+2],b[j+3]))>=item.skin.get_bind_count():
						expect(false,key+" weights")
						break
				for n in a[Mesh.ARRAY_NORMAL]:
					if not n.is_finite() or n.length_squared()<.95:
						expect(false,key+" normal")
						break
				for shape in mesh.surface_get_blend_shape_arrays(s):
					expect(shape[0].size()==a[0].size(),key+" movement")
	return points
func _initialize():go.call_deferred()
func go():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	c.equip("Base")
	await process_frame
	c.switch_body(1)
	c.equip("Base")
	c.show_page("Body")
	c.reset_zones()
	c.apply_zones()
	await process_frame
	var folder=OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "user://"
	var zero=rest(c,true)
	var start_scale=c.actor.scale
	var height=c.height_m
	expect(c.zone_controls.size()==27 and c.male_page.visible and not c.female.page.visible,"controls")
	var worst=0
	var total=0
	for key in c.zone_controls:
		var slider=c.zone_controls[key][0]
		for amount in [-100,-50,50,100]:
			slider.value=amount
			var start=Time.get_ticks_usec()
			c.apply_zones()
			var usec=Time.get_ticks_usec()-start
			total+=usec
			worst=maxi(worst,usec)
			var points=rest(c)
			var dist=0.
			for i in points.size():dist=maxf(dist,points[i].distance_squared_to(zero[i]))
			expect(dist>.0000001,key+" no effect")
			expect(c.zones[1][key]==amount,key+" value")
			expect(c.actor.scale.is_equal_approx(start_scale),key+" changed global scale")
			var delta=0.
			if key=="Leg length":delta=.00078*amount
			if key=="Torso Length":delta=.00048*amount
			expect(absf(c.height_m-height-delta*start_scale.x)<.0001,key+" height")
			print("SAMPLE ",key," | ",amount," | ",sqrt(dist)*1000.," | ",usec)
		slider.value=0
	c.apply_zones()
	expect(rest(c)==zero and c.shoulder_width.adjustments.is_empty(),"neutral drift")
	for inches in [54.,62.,69.5,74.,78.]:
		c.height_slider.value=inches
		expect(absf(c.height_m-inches*.0254)<.0001,"overall height")
	for index in 8:
		c.set_profile(index)
		c.apply_zones()
		expect(c.zones[1].preset==index and c.zones[1].height_in==78.,"preset")
	c.reset_zones()
	c.natural.button_pressed=false
	for key in c.zone_controls:c.change_zone(42,key)
	c.change_height(73.)
	c.apply_zones()
	var z=c.zones[1].duplicate(true)
	var posed=rest(c,true)
	var path=folder.path_join("MaleMorphTest.json")
	c.save_character(path)
	c.switch_body(0)
	c.change_zone(72,"Bust")
	c.apply_zones()
	c.switch_body(1)
	c.apply_zones()
	expect(rest(c)==posed,"switch")
	c.reset_zones()
	c.apply_zones()
	c.load_character(path)
	c.apply_zones()
	expect(rest(c)==posed and c.zones[1]==z,"disk round trip")
	var profile=c.character_profile().duplicate(true)
	profile.zones[1]={"height_in":69.5,"Leg length":100,"Chest":65,"Waist":-40,"Shoulders":55}
	expect(c.apply_character_profile(profile),"legacy load")
	c.apply_zones()
	expect(c.zones[1].Chest==65 and c.zones[1].Waist==-40 and absf(c.height_m-height)<.001,"legacy stature and values")
	var unit=Node3D.new()
	root.add_child(unit)
	var model=load("res://creator/character_assembly.gd").build(c,c.actor.get_parent(),unit)
	var mods=model.find_children("*","SkeletonModifier3D",true,false)
	expect(not mods.is_empty(),"assembly rig")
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
	expect(rest(c)==zero,"end drift")
	print("MALE_MORPHS 28 controls, vertices ",zero.size()," mean us ",total/108," worst us ",worst," failures ",failures)
	quit(int(not failures.is_empty()))
