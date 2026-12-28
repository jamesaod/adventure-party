extends SceneTree
const Detail=preload("res://creator/character_detail.gd")
var failures=[]
func _initialize():go.call_deferred()
func counts(mesh):
	var n=0
	for s in mesh.get_surface_count():
		n+=maxi(0,mesh.surface_get_array_index_len(s))/3 if mesh.surface_get_array_index_len(s)>0 else mesh.surface_get_array_len(s)/3
	return n
func check(c,src):
	var key=Detail.key(c,src)
	var lo=Detail.combat(c,src)
	var hi=src.mesh
	if src==c.fitted_head:
		if lo==hi or counts(lo)>4100 or counts(lo)<=0 or lo.get_surface_count()!=hi.get_surface_count():failures.append([key,counts(hi),counts(lo)])
	elif lo!=hi or counts(hi)<=0:
		failures.append(["hair must share portrait mesh",key])
	if lo!=Detail.combat(c,src):failures.append(["cache",key])
	for s in hi.get_surface_count():
		var a=hi.surface_get_arrays(s)
		var b=lo.surface_get_arrays(s)
		for slot in Mesh.ARRAY_INDEX:
			if (a[slot]==null)!=(b[slot]==null):failures.append([key,s,slot])
	var copy=c.combat_preview.copies.get(src)
	if not copy or copy.mesh!=lo or not copy.visible:failures.append(["preview",key])
	if src.skin and copy and (src.skin!=copy.skin or src.get_node(src.skeleton)!=copy.get_node(copy.skeleton)):failures.append(["skin",key])
	print("DETAIL ",key," ",counts(hi)," -> ",counts(lo))

func go():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	for sex in 2:
		c.switch_body(sex)
		c.equip("Base")
		c.player.pause()
		for face in (c.MALE_HEADS if sex else c.FEMALE_HEADS):
			c.pick_face(face)
			await process_frame
			check(c,c.fitted_head)
		c.pick_face(3 if sex else 6)
		for i in (c.MALE_CUTS if sex else c.FEMALE_CUTS):
			c.select_cut(i)
			await process_frame
			check(c,c.locks)
		c.select_cut(-1)
		await process_frame
		if c.combat_preview.copies[c.locks].visible:failures.append("bald")
	c.combat_preview.toggle.button_pressed=false
	if c.combat_preview.viewport.render_target_update_mode!=SubViewport.UPDATE_DISABLED:failures.append("hidden")
	c.combat_preview.toggle.button_pressed=true
	c.switch_body(0)
	c.equip("Sylvan")
	c.pick_face(7)
	c.select_cut(21)
	c.paint(Color("745230"),"Hair")
	c.change_zone(22,"Neck")
	c.outline_button.button_pressed=true
	await process_frame
	check(c,c.fitted_head)
	check(c,c.locks)
	if c.combat_preview.camera.get_cull_mask_value(19):failures.append("outline leak")
	c.outline_button.button_pressed=false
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
		if src.layers!=0 or proxy.get_parent()!=src.get_parent():failures.append(["mount",src.name])
		var found=0
		for dst in model.find_children("*","MeshInstance3D",true,false):
			if src==c.fitted_head and dst.mesh==src.mesh:failures.append("portrait face copied to combat")
			if dst.mesh==proxy.mesh:found+=1
		if found!=1:failures.append(["copy count",found,src.name])
	for mode in ["Stand","Walk","Run"]:
		var ap=model.get_node("Idle")
		ap.play(mode)
		ap.advance(.2)
		await process_frame
	print("DETAIL failures ",failures)
	quit(int(not failures.is_empty()))
