extends SceneTree
func _initialize():go.call_deferred()
func check_lips(c,failures):
	c.swatches.Lips[0].pressed.emit()
	var face=c.fitted_head.get_active_material(0)
	var natural=[]
	for item in c.head_colors:
		if item[1] in ["lip","lower"]:natural.append(item[0].albedo_color)
	var skin=c.dyes.Skin[1].color
	for i in [1,0]:
		c.swatches.Lips[i].pressed.emit()
		if c.dyes.Skin[1].color!=skin:failures.append([c.current,"lip dye changed skin"])
		if face is ShaderMaterial:
			var tint=face.get_shader_parameter("lip_color")
			if not tint is Color or not tint.is_equal_approx(c.lip_tint()) or (tint.a==0.)!=(i==0):
				failures.append([c.current,"lip mask",i])
		else:
			var j=0
			for item in c.head_colors:
				if item[1] not in ["lip","lower"]:continue
				if item[0].albedo_color.is_equal_approx(natural[j])!=(i==0):
					failures.append([c.current,item[1],"lip selection",i])
				j+=1
			if j==0:failures.append([c.current,"no lip material"])

func go():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	var vp=c.camera.get_viewport()

	var failures=[]
	var count=0
	for sex in 2:
		c.switch_body(sex)
		c.equip("Base")
		for face in (c.MALE_HEADS if sex else c.FEMALE_HEADS):
			c.pick_face(face)
			await process_frame
			for tone in ["ffe0c0","573328"]:
				c.paint(Color(tone),"Skin")
				check_lips(c,failures)
				var skin=c.fitted_head.get_active_material(0)
				if not skin is ShaderMaterial or not skin.get_shader_parameter("skin_color").is_equal_approx(Color(tone)) or not skin.get_shader_parameter("complexion") or (face<6 and not skin.get_shader_parameter("relief")):failures.append([face,tone])
				for id in c.dyes.Skin[3]:
					if not c.surfaces[id][0].albedo_texture:failures.append(id)
		c.pick_face(3 if sex else 6)
		for i in (c.MALE_CUTS if sex else c.FEMALE_CUTS):
			c.select_cut(i)
			c.paint(Color("85442b"),"Hair")
			await RenderingServer.frame_post_draw
			if c.hair_colors.is_empty():failures.append([sex,i,"missing hair"])
			for mat in c.hair_colors:
				if mat.get_shader_parameter("rigid_cut")!= (not c.loose_motion):failures.append([sex,i,"motion"])
			count+=1
	print("Character finishes, 7 faces, ",count," cuts. Failures ",failures)
	quit(int(not failures.is_empty()))
