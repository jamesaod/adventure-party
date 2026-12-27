extends RefCounted
const Detail=preload("res://creator/character_detail.gd")
const PORTRAIT_LAYER=17
const COMBAT_LAYER=18
const OUTLINE_LAYER=19
var viewport
var camera
var panel
var toggle
var copies={}
var yaw=deg_to_rad(38.)
var zoom=1.

func setup(c,nav):
	toggle=c.add(nav,Button.new())
	toggle.text="Combat view"
	toggle.toggle_mode=true
	toggle.button_pressed=true
	toggle.tooltip_text="Show or hide the isometric combat model"
	panel=c.add(nav,PanelContainer.new())
	panel.add_theme_stylebox_override("panel",c.box("101a24","576c7b"))
	panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var box=c.add(panel,SubViewportContainer.new())
	box.custom_minimum_size=Vector2(130,100)
	box.stretch=true
	box.tooltip_text="Drag to orbit  ·  Scroll to zoom  ·  Double-click to reset"
	box.gui_input.connect(orbit)
	viewport=c.add(box,SubViewport.new())
	viewport.world_3d=c.camera.get_world_3d()
	viewport.msaa_3d=Viewport.MSAA_4X
	camera=c.add(viewport,Camera3D.new())
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.environment=c.camera.environment.duplicate()
	camera.environment.background_color=Color("14212d")
	camera.set_cull_mask_value(PORTRAIT_LAYER,false)
	camera.set_cull_mask_value(OUTLINE_LAYER,false)
	c.camera.set_cull_mask_value(COMBAT_LAYER,false)
	toggle.toggled.connect(func(on):panel.visible=on)
	panel.visibility_changed.connect(refresh)
	refresh()

func refresh():
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if panel.is_visible_in_tree() else SubViewport.UPDATE_DISABLED

func orbit(e):
	if e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_LEFT|MOUSE_BUTTON_MASK_RIGHT):
		yaw-=e.relative.x*.016
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [4,5]:zoom=clampf(zoom*(.9 if e.button_index==4 else 1.1),.55,1.6)
		elif e.double_click:
			yaw=deg_to_rad(38.)
			zoom=1.

func sync(c):
	var mounted=c.actor.get_parent()!=c.camera.get_viewport()
	if not mounted and not panel.is_visible_in_tree():return
	# The same rig, clothing, lights and solver feed both views. Keep the
	# combat-only meshes outside actor so assembly cannot copy them twice.
	var focus=Vector3.UP*c.height_m*.51
	var pitch=deg_to_rad(25.)
	camera.position=focus+Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)*6.
	camera.look_at(focus)
	var aspect=float(viewport.size.y)/maxi(1,viewport.size.x)
	camera.size=maxf(2.25,aspect*1.27)*maxf(1.,c.height_m/1.78)*zoom
	for src in copies.keys():
		if not is_instance_valid(src) or src.is_queued_for_deletion():
			if is_instance_valid(copies[src]):copies[src].queue_free()
			copies.erase(src)
	for src in [c.fitted_head,c.locks,c.parts.BriarPony,c.parts.FieldSideBraid]:
		if not is_instance_valid(src):continue
		var dst=copies.get(src)
		if not src.mesh or not src.is_visible_in_tree():
			if is_instance_valid(dst):dst.hide()
			continue
		# The live duel and selected mosh unit move the actor out of the studio.
		# Attach to the same socket there to avoid a frame of hair lag.
		var host=src.get_parent() if mounted else c.camera.get_viewport()
		if not is_instance_valid(dst) or dst.get_parent()!=host:
			if is_instance_valid(dst):dst.queue_free()
			dst=MeshInstance3D.new()
			dst.set_meta("combat_copy",true)
			host.add_child(dst)
			copies[src]=dst
			if not mounted:
				dst.layers=1<<(COMBAT_LAYER-1)
				dst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		src.layers=0 if mounted else 1<<(PORTRAIT_LAYER-1)
		if dst.get_meta("source_id",0)!=src.mesh.get_instance_id():
			dst.mesh=Detail.combat(c,src)
			dst.set_meta("source_id",src.mesh.get_instance_id())
			dst.skin=src.skin
			var rig=src.get_node_or_null(src.skeleton)
			if rig is Skeleton3D:dst.skeleton=dst.get_path_to(rig)
		for s in dst.mesh.get_surface_count():
			var mat=src.get_active_material(s)
			if dst.get_surface_override_material(s)!=mat:dst.set_surface_override_material(s,mat)
		for i in src.get_blend_shape_count():dst.set_blend_shape_value(i,src.get_blend_shape_value(i))
		dst.global_transform=src.global_transform
		dst.show()
