extends SceneTree
func _initialize():go.call_deferred()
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
		for face in (3 if sex else 4):
			c.pick_face(face)
			await process_frame
			for tone in ["ffe0c0","573328"]:
				c.paint(Color(tone),"Skin")
				if face==3:
					var guard=c.fitted_head.get_active_material(0)
					if not guard is ShaderMaterial or not guard.get_shader_parameter("skin_color").is_equal_approx(Color(tone)):failures.append(["ScaleGuard",tone])
				var found=false
				for item in c.head_colors:
					if item[1]=="skin":found=true
					if item[1] in ["skin","brow"] or item[1].begins_with("Jaw tone"):
						if not item[0].albedo_texture:failures.append([sex,face,item[1]])
				if not found:failures.append([sex,face,"missing face"])
				for id in c.dyes.Skin[3]:
					if not c.surfaces[id][0].albedo_texture:failures.append(id)
		c.pick_face(0)
		for i in c.CUTS[sex].size():
			c.select_cut(i)
			c.paint(Color("85442b"),"Hair")
			await RenderingServer.frame_post_draw
			if i in [14,15]:
				for id in (["FieldSideBraid.Dark","FieldSideBraid.Gloss"] if i==14 else ["BriarPony.Root","BriarPony.Silk","BriarPony.Light"]):
					if not c.surfaces[id][0].albedo_texture:failures.append(id)
			else:
				if c.hair_colors.is_empty():failures.append([sex,i,"missing hair"])
				for mat in c.hair_colors:
					if mat.get_shader_parameter("rigid_cut")!= (not c.loose_motion):failures.append([sex,i,"motion"])
			count+=1
	print("Character finishes, 7 faces, ",count," cuts. Failures ",failures)
	quit(int(not failures.is_empty()))
