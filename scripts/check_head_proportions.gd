extends SceneTree

# Width, crown above the portrait origin, and depth in the authored meshes (mm).
# The Sylvan span includes the ears. Do not include the fitted neck in head height.
const SOURCE = [
	Vector3(177.783,118.175,219.777), Vector3(193.879,130.681,240.964),
	Vector3(177.780,118.172,224.505), Vector3(194.809,131.358,244.889),
	Vector3(262.056,118.175,219.777), Vector3(193.763,129.717,241.831)
]

func _initialize():
	create_timer(60).timeout.connect(func():quit(2))
	run.call_deferred()

func run():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	var failures=[]
	for k in 6:
		c.switch_body(k%2)
		c.reset_zones()
		c.equip("Base")
		c.pick_face(int(k/2))
		c.select_cut(0)
		c.apply_zones()
		await process_frame
		var mesh=c.fitted_head.mesh
		var bounds=mesh.get_aabb()
		var size=Vector3(bounds.size.x,bounds.end.y-c.PORTRAIT_CENTER.y,bounds.size.z)
		var factors=size*1000./SOURCE[k]
		var uniform=Vector3.ONE*c.portrait_factor
		var sole=c.parts.Feet.mesh.get_aabb().position.y
		var height=bounds.end.y-sole
		var chin=INF
		for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if absf(p.x)<.013 and p.z>.075:chin=minf(chin,p.y)
		var ratio=height/(bounds.end.y-chin)
		print(c.faces.get_item_text(int(k/2))," xyz ",factors," heads ",ratio)
		if factors.distance_to(uniform)>.001 or ratio<7.45 or ratio>7.70:failures.append([k,"skull"])
		# The socket is relative to a bone in the imported rig's units.
		var sk=c.socket.get_parent().get_parent()
		var rest=c.actor.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_rest(sk.find_bone("Head"))
		var mount=rest*c.socket.transform
		if mount.basis.get_scale().distance_to(uniform*1.05)>.001 or mount.origin.distance_to(c.PORTRAIT_CENTER)>.0001:
			failures.append([k,"socket",mount])
		if absf(height*c.actor.scale.y-c.DEFAULT_INCHES[k%2]*.0254)>.0001:failures.append([k,"stature"])
		c.change_height(72.)
		var data=c.character_profile()
		var helmet=c.parts.RivetHelm.skin.get_bind_pose(0)
		c.switch_body(1-k%2)
		if not c.apply_character_profile(data) or c.current!=k:failures.append([k,"profile"])
		if not c.parts.RivetHelm.skin.get_bind_pose(0).is_equal_approx(helmet):failures.append([k,"helmet"])
		if absf(height*c.actor.scale.y-1.8288)>.0001:failures.append([k,"custom height"])
	print("HEAD FIT failures ",failures)
	quit(int(not failures.is_empty()))
