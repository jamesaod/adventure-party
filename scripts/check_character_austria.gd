extends SceneTree
var c
var d
func _initialize():
	create_timer(120).timeout.connect(func():quit(2))
	go.call_deferred()
func go():
	d=OS.get_environment("AP_AUSTRIA_REVIEW")
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	c=app.screen.get_child(-1)
	c.switch_body(1)
	c.equip("Base")
	var errors=[]
	for id in c.MALE_HEADS:
		c.pick_face(id)
		c.select_cut(14)
		await process_frame
		if not c.locks.visible or c.parts.FieldSideBraid.visible:errors.append(["hair",id])
		if c.portrait_paused:errors.append(["motion",id])
		var record=JSON.parse_string(JSON.stringify(c.character_profile()))
		c.switch_body(0)
		c.select_cut(14)
		if c.cut!=20 or not c.locks.visible or c.parts.FieldSideBraid.visible:errors.append("braid")
		if not c.apply_character_profile(record) or c.current!=1+2*id or c.cut!=14:errors.append(["restore",id])
	c.pick_face(3)
	for cut in c.MALE_CUTS:
		c.select_cut(cut)
		if c.current!=7 or not c.locks.visible:errors.append(["cross fit",cut])
	c.select_cut(14)
	for key in ["Hair","Skin","Eyes","Lips"]:
		c.paint(Color(c.PALETTES[key][3]),key)
	var profile=JSON.parse_string(JSON.stringify(c.character_profile()))
	c.pick_face(4)
	c.select_cut(15)
	if not c.apply_character_profile(profile) or c.current!=7 or c.cut!=14:errors.append("reload")
	if c.character_profile().colors!=profile.colors:errors.append("colors")
	c.show_page("Head")
	c.frame("Face")
	c.play(1,0)
	c.player.pause()
	c.player.seek(.11,true)
	for i in 4:await process_frame
	if d:
		root.get_texture().get_image().save_png(d+"/CreatorInstalled.png")
		c.select_cut(-1)
		await views("InstalledBare")
		c.select_cut(14)
		await views("Installed")
	var max_gap=0.
	var shots=Image.create(1024,1280,false,Image.FORMAT_RGB8)
	var preview=Image.create(900,400,false,Image.FORMAT_RGB8)
	for width in [0,-100,100]:
		c.zones[1].Neck=width
		c.apply_zones()
		await process_frame
		var va=c.fitted_head.mesh.surface_get_arrays(0)
		var vb=c.parts.BaseTorso.mesh.surface_get_arrays(0)
		var pairs=[]
		# First row of the three added 20-vertex loops follows the male collar.
		for i in range(va[0].size()-60,va[0].size()-40):
			var best=-1
			var dist=INF
			for j in vb[0].size():
				var r=va[0][i].distance_to(vb[0][j])
				if r<dist:
					best=j
					dist=r
			pairs.append([i,best])
		for k in 5:
			c.play(k,0)
			c.player.pause()
			if not width:print("clip ",c.player.assigned_animation)
			for tick in 8:
				c.player.seek(c.player.current_animation_length*tick/8.,true)
				c.actor.rotation_degrees.y=[0,45,90,180][tick/2]
				await process_frame
				for pair in pairs:
					var gap=posed(c.fitted_head,va,pair[0]).distance_to(posed(c.parts.BaseTorso,vb,pair[1]))
					max_gap=maxf(max_gap,gap)
				c.camera.position=c.socket.global_position+Vector3(0,-.049,1.12)
				c.camera.rotation=Vector3.ZERO
				await RenderingServer.frame_post_draw
				if d and not width:
					if tick%2==0:shots.blit_rect(crop(256),Rect2i(0,0,256,256),Vector2i(tick/2*256,k*256))
					if tick in [0,4]:
						var view=c.combat_preview.viewport.get_texture().get_image()
						view.convert(Image.FORMAT_RGB8)
						view.resize(180,200)
						preview.blit_rect(view,Rect2i(0,0,180,200),Vector2i(k*180,0 if tick==0 else 200))
				for part in [c.fitted_head,c.locks]:
					var copy=c.combat_preview.copies.get(part)
					if not part.visible or not copy or not copy.visible:errors.append([part.name,k,tick])
					elif (copy.mesh==part.mesh)!=(part==c.locks):errors.append(["detail",part.name,k,tick])
		print("width ",width," cumulative gap mm ",max_gap*1000.)
	if max_gap>.0001:errors.append("separation")
	if d:
		preview.save_png(d+"/InstalledDistance.png")
		shots.save_png(d+"/InstalledMotion.png")
	c.zones[1].Neck=0
	c.apply_zones()
	for outfit in ["Sylvan","Base"]:
		c.equip(outfit)
		await process_frame
		if c.current!=7 or c.cut!=14 or not c.fitted_head.visible:errors.append(outfit)
	for helmet in ["RivetHelm","WayfarerHat",""]:
		c.choose(c.spec.slots.Helmet.find(helmet),"Helmet")
		await process_frame
		if c.locks.visible==(helmet=="RivetHelm"):errors.append(["helm",helmet])
	var staging=Node3D.new()
	root.add_child(staging)
	c.actor.reparent(staging,false)
	c.hide()
	await process_frame
	var unit=Node3D.new()
	root.add_child(unit)
	var model=preload("res://creator/character_assembly.gd").build(c,staging,unit)
	for src in [c.fitted_head,c.locks]:
		var proxy=c.combat_preview.copies[src]
		var found=0
		for dst in model.find_children("*","MeshInstance3D",true,false):
			if dst.mesh==proxy.mesh:found+=1
		if found!=1:errors.append(["combat",src.name,found])
	print("Austria 120 samples. Failures ",errors)
	quit(int(not errors.is_empty()))
func crop(sz):
	var im=c.camera.get_viewport().get_texture().get_image()
	var n=mini(im.get_width(),im.get_height())
	var out=im.get_region(Rect2i((im.get_width()-n)/2,(im.get_height()-n)/2,n,n))
	out.convert(Image.FORMAT_RGB8)
	out.resize(sz,sz,Image.INTERPOLATE_LANCZOS)
	return out
func views(label):
	var board=Image.create(800,800,false,Image.FORMAT_RGB8)
	for k in 4:
		c.actor.rotation_degrees.y=[0,180,-90,90][k]
		for i in 2:await process_frame
		c.camera.position=c.socket.global_position+Vector3(0,-.026,.86)
		c.camera.rotation=Vector3.ZERO
		await RenderingServer.frame_post_draw
		board.blit_rect(crop(400),Rect2i(0,0,400,400),Vector2i(k%2,k/2)*400)
	board.save_png(d+"/"+label+".png")
	c.actor.rotation.y=0



func posed(piece,a,i):
	var sk=c.parts.Head.get_parent()
	var v=a[Mesh.ARRAY_VERTEX][i]
	var p=Vector3.ZERO
	for k in 4:
		var w=a[Mesh.ARRAY_WEIGHTS][4*i+k]
		if w==0:continue
		var j=a[Mesh.ARRAY_BONES][4*i+k]
		var id=piece.skin.get_bind_bone(j)
		if id<0:id=sk.find_bone(piece.skin.get_bind_name(j))
		p+=w*(sk.get_bone_global_pose(id)*piece.skin.get_bind_pose(j)*v)
	return sk.global_transform*p
