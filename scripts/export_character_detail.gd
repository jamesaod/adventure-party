extends SceneTree
# Export only topology and rest positions. Combat remaps retain the live fit, UVs and skin.
func _initialize():go.call_deferred()

func dump_mesh(tag,node):
	var f=FileAccess.open(OS.get_environment("AP_DETAIL_DIR").path_join("detail_"+tag)+".raw",FileAccess.WRITE)
	var mesh=node.mesh
	f.store_32(mesh.get_surface_count())
	for s in mesh.get_surface_count():
		var a=mesh.surface_get_arrays(s)
		var idx=a[Mesh.ARRAY_INDEX]
		f.store_32(a[0].size())
		f.store_32(0 if idx==null else idx.size())
		f.store_buffer(a[0].to_byte_array())
		if idx!=null:f.store_buffer(idx.to_byte_array())
	f.close()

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
		for face in (3 if sex else 4):
			c.pick_face(face)
			await process_frame
			dump_mesh("face%d"%c.current,c.fitted_head)
		c.pick_face(0)
		for i in c.CUTS[sex].size():
			c.select_cut(i)
			await process_frame
			var node=c.parts.FieldSideBraid if i==14 else (c.parts.BriarPony if i==15 else c.locks)
			dump_mesh("cut%d_%d"%[sex,i],node)
	quit()
