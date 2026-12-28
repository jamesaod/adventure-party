extends MarginContainer

signal back
const SAVE = "user://rowan_creator.json"
var spec: Dictionary
var parts := {}
var variants := [{},{}]
var body_select: OptionButton
var surfaces := {}
var dyes := {}
var gear := {}
var choices := {}
var actor: Node3D
var camera: Camera3D
var player: AnimationPlayer
var title: LineEdit
var notice: Label
var pose: OptionButton
var sword_models := [{},{}]

# Translate the arm chains after animation so even paused poses and hand sockets follow.
class ShoulderWidth extends SkeletonModifier3D:
	var adjustments=[]
	func _process_modification():
		var sk=get_skeleton()
		if not sk:return
		for entry in adjustments:
			sk.set_bone_pose_position(entry[0],sk.get_bone_pose_position(entry[0])+entry[1])

var shoulder_width=ShoulderWidth.new()

func setup_swords(panel):
	var skeleton = actor.find_children("*","Skeleton3D",true,false)[0]
	skeleton.add_child(shoulder_width)
	var fighter = preload("res://creator/fighter.gd").definition()
	for item in fighter.equipment:
		var key = "Sword" if item.slot=="main" else "Offhand"
		var socket = BoneAttachment3D.new()
		skeleton.add_child(socket)
		socket.bone_name = item.bone
		var mount = add(socket,Node3D.new())
		mount.transform = preload("res://actor.gd").matrix_from_array(item.matrix)
		mount.add_child(load(fighter.equipment_root.path_join(item.file)).instantiate())
		sword_models[0][key] = parts[key]
		sword_models[1][key] = mount
		parts[key].hide()
		parts[key] = mount
	var toggle = add(panel,CheckBox.new())
	toggle.text = "Combat swords"
	toggle.button_pressed = true
	toggle.toggled.connect(use_combat_swords)

func use_combat_swords(enabled):
	for key in sword_models[0]:
		var shown = parts[key].visible
		parts[key].hide()
		parts[key] = sword_models[int(enabled)][key]
		parts[key].visible = shown
	refresh_dyes()
	zones_dirty=true

func add(parent, item, grow=false):
	parent.add_child(item)
	if grow:
		item.size_flags_horizontal = SIZE_EXPAND_FILL
	return item

func caption(parent, value, accent=false):
	var label = add(parent, Label.new(), true)
	label.text = value
	if accent:
		label.add_theme_color_override("font_color",Color("ebcf90"))
	return label

func action(parent, value, fn):
	var b = add(parent, Button.new())
	b.text = value
	b.pressed.connect(fn)
	return b

func column(parent, heading):
	var panel = add(parent, VBoxContainer.new())
	panel.custom_minimum_size.x = 280
	caption(panel,heading,true)
	var sc = add(panel,ScrollContainer.new())
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	return add(sc,VBoxContainer.new(),true)

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:
		add_theme_constant_override("margin_"+edge,20)
	var style = Theme.new()
	style.default_font = ThemeDB.fallback_font
	style.default_font_size = 16
	for key in ["normal","hover","pressed","focus"]:
		style.set_stylebox(key,"Button",box({"normal":"192634","hover":"263c4b","pressed":"304757","focus":"283e50"}[key],"d9b474" if key=="pressed" else "40505e"))
	style.set_color("font_color","Button",Color("e3e5df"))
	theme = style
	var bg=add(self,ColorRect.new())
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.color=Color("101822")
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	spec = JSON.parse_string(FileAccess.get_file_as_string("res://creator/catalog.json"))
	spec.erase("knight")
	spec.erase("rose")
	for id in RETIRED:
		spec.slots[RETIRED[id]].erase(id)
	for slot in ["Greaves","Hauberk"]:
		if not spec.maleParts.has(slot):spec.maleParts.append(slot)
	var stack = add(self,VBoxContainer.new())
	stack.add_theme_constant_override("separation",14)
	var bar = add(stack,HBoxContainer.new())
	action(bar,"\u2039  Main menu",func(): back.emit())
	caption(bar,"   CHARACTER CREATOR",true)
	title = add(bar,LineEdit.new())
	title.custom_minimum_size.x = 210
	title.max_length = 50
	title.text = spec.name
	action(bar,"Save",save_character)
	action(bar,"Load",load_character)
	outline_button=add(bar,Button.new())
	outline_button.text="Base silhouette"
	outline_button.toggle_mode=true
	outline_button.toggled.connect(toggle_outline)
	var body = add(stack,HBoxContainer.new())
	body.add_theme_constant_override("separation",16)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var center=add(body,VBoxContainer.new(),true)
	var nav=add(body,VBoxContainer.new())
	nav.custom_minimum_size.x=182
	nav.add_theme_constant_override("separation",10)
	caption(nav,"APPEARANCE",true)
	var sc=add(body,ScrollContainer.new())
	sc.custom_minimum_size.x=420
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	for key in ["Head","Body","Equipment","Dyes"]:
		var tab=action(nav,key,show_page.bind(key))
		tab.custom_minimum_size.y=54
		tab.toggle_mode=true
		tab.alignment=HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_stylebox_override("pressed",box("273d4d","e3be80",2))
		tabs[key]=tab
		pages[key]=add(sc,VBoxContainer.new(),true)
		pages[key].add_theme_constant_override("separation",10)
		if key!="Head":caption(pages[key],key.to_upper(),true)
	var left=pages.Equipment
	var right=pages.Dyes
	show_page("Head")
	var sex_row=add(nav,HBoxContainer.new())
	for i in 2:
		sex_buttons.append(choice_button(sex_row,["Female","Male"][i],switch_body.bind(i)))
	nav.move_child(sex_row,1)
	body_select = add(pages.Head,OptionButton.new())
	body_select.hide()
	body_select.add_item("Female")
	body_select.add_item("Male")
	body_select.item_selected.connect(switch_body)
	caption(left,"Outfit")
	var sets = add(left,HBoxContainer.new())
	for key in ["Base","Sylvan"]:
		action(sets,key,equip.bind(key))
	for id in mail.LABELS:
		var btn=action(left,mail.LABELS[id],equip_mail.bind(id))
		if id=="ScaleMail":scale_button=btn
	basic_button=action(left,"Women's Peasant Test 1",equip.bind("Basic"))
	briar_button=add(left,HBoxContainer.new())
	action(briar_button,"Briar \u00b7 Olive",equip.bind("Briar"))
	action(briar_button,"Briar \u00b7 Linen",equip.bind("BriarLinen"))
	field_button=action(left,"Women's Peasant Test 2",equip.bind("Field"))
	var gowns=add(left,HBoxContainer.new())
	dress_button=action(gowns,"Linen Dress",equip.bind("Dress"))
	slit_button=action(gowns,"Side Slits",equip.bind("SlitDress"))
	action(gowns,"Wizard Robe",equip.bind("Wizard"))
	tartan_button=add(left,CheckBox.new())
	tartan_button.text="Tartan dress fabric"
	tartan_button.toggled.connect(func(on):
		if on and gear.get("Torso")!="LinenDress":equip("Dress")
	)
	action(left,"Leather Armor",equip.bind("Leather"))
	action(left,"Hart Leather",equip.bind("Hart"))
	action(left,"Everyday Linen",equip.bind("EverydayLinen"))
	action(left,"Rolled Work Shirt",equip.bind("WorkLinen"))
	action(left,"Studded Leather",equip.bind("Studded"))
	action(left,"Brigandine",equip.bind("Brigandine"))
	var tests=add(center,HBoxContainer.new())
	var readout=add(tests,Label.new())
	readout.custom_minimum_size.x=175
	weight_slider=add(tests,HSlider.new(),true)
	weight_slider.min_value=.5
	weight_slider.max_value=4.
	weight_slider.step=.1
	weight_slider.tooltip_text="Preview only - Sylvan cloak, tunic and sleeves"
	weight_slider.value_changed.connect(func(value):
		readout.text="Cloth weight  %.1fx"%value
		if parts.has("SylvanCloak"):parts.SylvanCloak.wool_mass=value
	)
	weight_slider.value=2.
	action(tests,"Reset",func():weight_slider.value=2.)
	var live_cloak=add(tests,CheckBox.new())
	live_cloak.text="Live cloth"
	live_cloak.tooltip_text="Force live mantle, Sylvan and wizard simulations"
	live_cloak.toggled.connect(func(on):parts.SylvanCloak.set_meta("force_live",on))
	expand_model=action(bar,"Expand view",func():
		var expanded=expand_model.button_pressed
		nav.visible=not expanded
		sc.visible=not expanded
		tests.visible=not expanded
		expand_model.text="Restore panels" if expanded else "Expand view"
	)
	expand_model.toggle_mode=true
	expand_model.tooltip_text="Toggle editing panels. Double-click the model to reset zoom and pan."
	var view=add(center,TextureRect.new(),true)
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	view.mouse_filter=Control.MOUSE_FILTER_STOP
	view.clip_contents=true
	view.gui_input.connect(orbit)
	var vp = add(view,SubViewport.new())
	vp.own_world_3d=true
	vp.msaa_3d=Viewport.MSAA_4X
	view.texture=vp.get_texture()
	camera=add(vp,Camera3D.new())
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.set_cull_mask_value(19,false)
	outline_view=view
	view.resized.connect(resize_model_view)
	resize_model_view()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("2d4052")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c6dafa")
	env.ambient_light_energy=.48
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=.97
	env.ssao_enabled=true
	env.ssao_radius=.075
	env.ssao_intensity=.84
	env.ssao_detail=.4
	env.ssao_light_affect=.35
	camera.environment=env
	# Reference study directions, converted from Z up to Y up.
	for spec_light in [[Vector3(-2,3,3),1.56,"fff7f6",.39],[Vector3(2,1,2),.58,"c3d8ff",.24],[Vector3(1,2,-2),1.42,"c4d4ff",.36]]:
		var light=add(vp,DirectionalLight3D.new())
		light.position=spec_light[0]
		light.look_at(Vector3.ZERO)
		light.light_energy=spec_light[1]
		light.light_color=Color(spec_light[2])
		light.light_specular=spec_light[3]
		light.shadow_enabled=false
	actor = add(vp,load("res://creator/rowan.glb").instantiate())
	player = actor.find_children("*","AnimationPlayer",true,false)[0]
	for m in actor.find_children("Part_*","MeshInstance3D",true,false):
		var key = m.name.trim_prefix("Part_")
		var male = key.begins_with("Male")
		var slot = key.trim_prefix("Male")
		if slot in spec.maleParts: variants[int(male)][slot] = m
		if not male: parts[slot] = m
		m.visible = not male and slot not in RETIRED
		for i in m.mesh.get_surface_count():
			var original = m.mesh.surface_get_material(i)
			var id = original.resource_name.trim_prefix("Male")
			if not surfaces.has(id): surfaces[id] = [original.duplicate(),original.albedo_color]
			m.set_surface_override_material(i,surfaces[id][0])
	for sex in 2:
		fit_neck(variants[sex].Head,sex,false)
		fit_wrist(variants[sex].Hands)
	setup_swords(left)
	setup_basics()
	preload("res://creator/hart_leather.gd").install(self)
	everyday_material=preload("res://creator/everyday_linen.gd").install(self)
	mail.register_guard_parts(self)
	for sex in 2:fit_wrist(variants[sex].SylvanTunic,true,variants[sex].BaseLegs)
	for sex in 2:fit_wrist(variants[sex].BasicTunic,true)
	preload("res://creator/finishes.gd").apply(surfaces)
	for id in surfaces:
		if id in ["BriarPony.Root","BriarPony.Silk","BriarPony.Light","FieldSideBraid.Dark","FieldSideBraid.Gloss"] or id.begins_with("Hair.") or id.begins_with("Auburn."):
			finish_hair(surfaces[id][0])
	setup_zones()
	for slot in spec.slots:
		if slot!="Hair":caption(left,"Off hand" if slot=="Shield" else slot)
		var select = add(pages.Head if slot=="Hair" else left,OptionButton.new())
		choices[slot] = select
		for id in spec.slots[slot]:
			select.add_item(spec.labels.get(id,id) if id else "None")
		select.item_selected.connect(choose.bind(slot))
	choices.Hair.hide()
	# Keep iteration order for preset/save operations. Put Armor next to Torso on screen.
	var armor_label=left.get_child(choices.Armor.get_index()-1)
	left.move_child(armor_label,choices.Torso.get_index()+1)
	left.move_child(choices.Armor,choices.Torso.get_index()+2)
	# Face-only dyes use the same profile and swatch path without garment surfaces.
	for channel in spec.channels + [["Lips",[]]]:
		var row = add(right,HBoxContainer.new())
		caption(row,channel[0])
		var picker = add(row,ColorPickerButton.new())
		picker.custom_minimum_size = Vector2(68,30)
		picker.edit_alpha = false
		var ref = Color(PALETTES.Lips[0]) if channel[0]=="Lips" else surfaces[channel[1][0]][1]
		picker.color = ref
		dyes[channel[0]] = [row,picker,ref,channel[1]]
		picker.color_changed.connect(paint.bind(channel[0]))
		action(row,"\u21ba",paint.bind(ref,channel[0]))
	var tools = add(center,HBoxContainer.new())
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	for label in ["Front","Back","Face"]:
		action(tools,"Full body" if label=="Front" else label,frame.bind(label))
	pose = add(tools,OptionButton.new())
	for clip in ["Combat","Stand","Walk","Jog","Run","Death"]:
		pose.add_item(clip)
	pose.item_selected.connect(play)
	motion_button=action(tools,"Play / Pause",toggle)
	caption(center,"Drag to rotate   ·   Scroll to zoom   ·   Right-drag to pan").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice = caption(stack,"",true)
	apply_stature(0)
	equip("Basic")
	setup_faces(pages.Head)
	paint(Color("ebaf87"),"Skin")
	# Hair inherits the character dye. No face or style supplies a color.
	paint(Color("537772"),"Eyes")
	if FileAccess.file_exists(SAVE): load_character()
	frame("Front")
	play(1,0.0)
	combat_preview.setup(self,nav)

func open_head_review():
	switch_body(0)
	equip("Base")
	pick_face(6)
	select_cut(20)
	paint(Color("f6c7a4"),"Skin")
	paint(Color("573828"),"Eyes")
	paint(Color(PALETTES.Lips[0]),"Lips")
	show_page("Head")
	play(1,0.)
	frame("Face")

var combat_preview=preload("res://creator/combat_preview.gd").new()
const DEFAULT_INCHES=[64.0,69.5]
var height_slider:HSlider
var height_label:Label
var model_zoom:=1.0
var model_pan:=Vector2.ZERO
var expand_model:Button
var height_m=1.6256
var face_view := false

func apply_stature(index):
	# The modular meshes share a metre-based bind space. Ignore shoes and hair.
	var skull = fitted_head if modern and is_instance_valid(fitted_head) and current%2==index else parts.Head
	var crown = skull.mesh.get_aabb().end.y
	var sole = parts.Feet.mesh.get_aabb().position.y
	var inches=float(zones[index].get("height_in",DEFAULT_INCHES[index]))
	height_m=inches*.0254
	height_slider.set_value_no_signal(inches)
	var half="\u00bd" if inches!=floor(inches) else ""
	height_label.text="%d\u2032 %d%s\u2033" % [int(inches)/12,int(inches)%12,half]
	height_label.tooltip_text="%.1f cm"%(height_m*100)
	if index==0:
		var z=zones[0]
		var factor=1.+.001*z.get("Overall Height",0)
		actor.scale=Vector3.ONE*(1.6256*factor/(crown-sole))
		height_m=1.6256*factor+actor.scale.x*FemaleBody.SCALE*(.00072*z.get("Leg Length",0)+.00044*z.get("Torso Length",0))
		female.stature.text="Stature    %.1f cm    ·    %.1f in"%[height_m*100.,height_m/.0254]
	else:
		actor.scale = Vector3.ONE * (height_m / (crown - sole))
		height_m+=actor.scale.x*MaleBody.length_delta(zones[1])
		male.stature.text="Stature    %.1f cm    ·    %.1f in"%[height_m*100.,height_m/.0254]
	update_model_camera()

# The main view supersamples independently of the smaller combat view.
# Limit the backing texture when the panel expands on a large display.
func resize_model_view():
	if not camera or outline_view.size.y<2 or outline_view.size.x<2:return
	var size_px:Vector2=outline_view.size
	var density=minf(2.,sqrt(3200000./(size_px.x*size_px.y)))
	camera.get_viewport().size=Vector2i((size_px*density).round())
	update_model_camera()

func update_model_camera():
	var hat=gear.get("Helmet","")=="WayfarerHat"
	var span=height_m*(1.29 if hat else 1.11)
	var y=height_m*(.587 if hat else .506)
	if face_view:
		span=height_m*(.48 if hat else .292)
		y=height_m*(.978 if hat else .891)
	camera.size=span*model_zoom
	camera.position=Vector3(model_pan.x,y+model_pan.y,4.)
	camera.rotation=Vector3.ZERO




var wardrobe_cycles=preload("res://creator/wardrobe_cycles.gd").new()
var wizard_motion=preload("res://creator/wizard_motion.gd").new()
var tartan_button
var slit_button
var dress_slits=false
var dress_button
var long_cloth
func switch_body(index, change_hair=true):
	hem_motion.clear()
	var changed = player.assigned_animation.begins_with("Male") != (index==1)
	if change_hair and index!=active_body:
		body_cuts[active_body]=cut
		cut=body_cuts[index]
	active_body=index
	body_select.select(index)
	basic_button.visible=index==0
	briar_button.visible=index==0
	field_button.visible=index==0
	dress_button.visible=index==0
	slit_button.visible=index==0
	tartan_button.visible=index==0
	for slot in ["Torso","Legs","Belt","Boots"]:
		var options=spec.slots[slot]
		var select=choices[slot]
		var limit=options.size()-(1 if slot=="Boots" else (4 if slot=="Torso" else (3 if slot=="Legs" else 1))) if index==1 else options.size()
		if options.find(gear[slot])>=limit:gear[slot]=options[0]
		while select.item_count>limit:select.remove_item(select.item_count-1)
		while select.item_count<limit:select.add_item(spec.labels[options[select.item_count]])
	scale_button.visible=index==0
	choices.Armor.set_item_disabled(spec.slots.Armor.find("ScaleMail"),index==1)
	choices.Armor.set_item_disabled(1,index==1)
	if index==1 and gear.get("Armor","") in ["Kestrel","ScaleMail"]:gear.Armor=""
	choices.Belt.disabled=index==1
	for slot in spec.maleParts:
		parts[slot].visible = false
		parts[slot] = variants[index][slot]
	parts.Head.visible = true
	refresh_zones()
	if changed: switch_motion()
	if change_hair:
		gear.Hair = "Crop" if index else "Hair"
	if gear.get("Armor")=="Kestrel" and gear.Torso not in KESTREL_TOPS:gear.Torso="BasicTunic"
	for slot in choices: choose(spec.slots[slot].find(gear[slot]),slot)

var loose_hair := {}
var tucked_hair := {}

func fit_hair():
	var style = gear.get("Hair","")
	if not style: return
	var hair = parts[style]
	if not loose_hair.has(style): loose_hair[style] = hair.mesh
	var original = loose_hair[style]
	var male = body_select.selected == 1
	var key = style + str(male) + str(gear.get("Cape","")!="")
	var worn = gear.get("Helmet","") == "RivetHelm"
	if worn and not tucked_hair.has(key):
		var fitted = ArrayMesh.new()
		for i in original.get_surface_count():
			var arrays = original.surface_get_arrays(i)
			var vertices = arrays[Mesh.ARRAY_VERTEX]
			# The two loose fringe strips are the only Flaxen geometry forward
			# of the cheeks below the brow. Omit them only on the helmet mesh.
			if style == "Flaxen" and original.surface_get_material(i).resource_name == "Flaxen.sun":
				var indices = arrays[Mesh.ARRAY_INDEX]
				var kept := PackedInt32Array()
				for start in range(0,indices.size(),3):
					var fringe := false
					for corner in 3:
						var v = vertices[indices[start+corner]]
						if v.z > .070 and v.y < 1.70:
							fringe = true
							break
					if not fringe: kept.append_array(indices.slice(start,start+3))
				arrays[Mesh.ARRAY_INDEX] = kept
			var shape = 0 if style=="Auburn" and original.get_blend_shape_count()>0 else -1
			if shape >= 0 and not gear.get("Cape",""):
				var target_vertices = original.surface_get_blend_shape_arrays(i)[shape][Mesh.ARRAY_VERTEX]
				for j in vertices.size():
					vertices[j] = target_vertices[j] if original.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else vertices[j]+target_vertices[j]
			for j in vertices.size():
				var p = vertices[j]
				var center = -0.012 if male else -0.003
				var radial = Vector2(p.x,p.z-center)
				var front = maxf(0,radial.normalized().y)
				var rim = (1.674 if male else 1.694) + .062*pow(front,3)
				var t = smoothstep(rim-.055,rim+.002,p.y)
				var u = clampf((p.y-rim)/.17,0,1)
				var r = radial.limit_length(.103*(1-.72*u*u))
				vertices[j] = p.lerp(Vector3(r.x,minf(p.y,rim+.115),center+r.y),t)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			fitted.surface_set_material(i,original.surface_get_material(i))
		tucked_hair[key] = fitted
	var target = tucked_hair[key] if worn else original
	if hair.mesh != target:
		hair.mesh = target
		for i in target.get_surface_count():
			hair.set_surface_override_material(i,surfaces[target.surface_get_material(i).resource_name][0])

var travel_cloak
# Underlayers keep their original geometry and dyes when armor is removed.
# The base jersey includes a continuous torso patch and four disconnected
# strap strips. Keep just the patch that joins the lower torso when armored.
func base_under_armor(data):
	var pts=data[Mesh.ARRAY_VERTEX]
	var triangles=data[Mesh.ARRAY_INDEX]
	var links=[]
	links.resize(pts.size())
	var queue=[]
	var keep={}
	for i in pts.size():
		links[i]=[]
		if pts[i].y<1.30:
			queue.append(i)
			keep[i]=true
	for f in range(0,triangles.size(),3):
		for k in 3:links[triangles[f+k]].append(triangles[f+(k+1)%3])
	while not queue.is_empty():
		for neighbor in links[queue.pop_back()]:
			if not keep.has(neighbor):
				queue.append(neighbor)
				keep[neighbor]=true
	var patch=PackedInt32Array()
	for i in triangles:
		if keep.has(i):patch.append(i)
	data[Mesh.ARRAY_INDEX]=patch

const KESTREL_TOPS = ["BasicTunic","Blouse","SylvanTunic","BaseTorso"]
var covered_trim := {}
var invisible_trim:ShaderMaterial
func fit_kestrel():
	if not invisible_trim:
		invisible_trim=ShaderMaterial.new()
		invisible_trim.shader=Shader.new()
		invisible_trim.shader.code="shader_type spatial; void fragment(){discard;}"
	for item in covered_trim:
		for pair in covered_trim[item]:item.set_surface_override_material(pair[0],pair[1])
	covered_trim.clear()
	if gear.get("Armor")!="Kestrel":return
	var top=parts[gear.Torso]
	var hidden=[]
	for i in top.mesh.get_surface_count():
		var tag=top.mesh.surface_get_material(i).resource_name
		if gear.Torso=="BaseTorso" and tag=="Black jersey":
			hidden.append([i,top.get_surface_override_material(i)])
			top.set_surface_override_material(i,surfaces["Head.face"][0])
		elif tag in ["Hide","Laces","Brass","Belt"] or (tag=="Bronze" and top.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX][0].y<1.2):
			hidden.append([i,top.get_surface_override_material(i)])
			top.set_surface_override_material(i,invisible_trim)
	covered_trim[top]=hidden

var mail=preload("res://creator/mail_armor.gd").new()
var scale_button

func equip_mail(id):
	choose(spec.slots.Armor.find(id),"Armor")
	if gear.Armor=="ScaleMail":choose(spec.slots.Tassets.find("ScaleTassets"),"Tassets")
	if gear.Armor in ["Ashscale","ScaleMail"]:
		for area in mail.GUARD:choose(spec.slots[area].find(mail.GUARD[area]),area)

func choose(index,slot):
	# Also covers legacy outfits loaded by apply_character_profile.
	if slot=="Armor" and body_select.selected==1 and spec.slots.Armor[index] in ["Kestrel","ScaleMail"]:index=0
	var scale_equipped=gear.get("Armor","")=="ScaleMail"
	if slot=="Tassets" and (spec.slots.Tassets[index]=="ScaleTassets")!=scale_equipped:index=0
	if slot!="Tassets" and mail.LABELS.has(gear.get("Armor","")) and mail.BASE.has(slot) and not mail.compatible(slot,spec.slots[slot][index]):
		choose(0,"Armor")
	if body_select.selected==1 and spec.slots[slot][index] in ["BriarTop","BriarSkirt","LinenDress","Blouse","Gathered","SashBelt","FieldBlouse","FieldGathered","FieldWaist","FieldHighBoots"]:index=0
	if slot=="Tabard" and gear.get("Torso","") not in ["Harness","StuddedHarness"]:index=0
	if slot=="Tassets" and index>0 and not scale_equipped:
		if spec.slots.Tassets[index]=="HartGuards":
			if gear.get("Torso","")!="HartCoat":index=0
		elif gear.get("Torso","") not in ["Harness","StuddedHarness"]:index=0
	if slot=="Belt" and (gear.get("Armor")=="Kestrel" or gear.get("Torso") in ["SylvanTunic","BasicTunic","LinenDress","WizardRobe","HartCoat","EverydayLinen","WorkLinen"]):index=0
	var was_hat=gear.get("Helmet")=="WayfarerHat"
	var was_long=gear.get("Torso") in ["LinenDress","WizardRobe","EverydayLinen","WorkLinen"]
	var was_mail=mail.LABELS.has(gear.get("Armor",""))
	gear[slot] = spec.slots[slot][index]
	if slot=="Armor" and mail.LABELS.has(gear.Armor):
		for area in mail.BASE:
			if area=="Tassets" and gear.Armor=="ScaleMail":
				if not scale_equipped:choose(spec.slots.Tassets.find("ScaleTassets"),area)
			elif not mail.compatible(area,gear.get(area)):
				choose(spec.slots[area].find(mail.BASE[area]),area)
	if slot=="Armor" and gear.Armor=="Kestrel":
		if gear.Torso not in KESTREL_TOPS:choose(spec.slots.Torso.find("BasicTunic"),"Torso")
		if gear.get("Belt",""):choose(0,"Belt")
	if slot=="Torso" and gear.Torso not in KESTREL_TOPS and gear.get("Armor","")=="Kestrel":choose(0,"Armor")
	if slot=="Armor" or slot=="Torso":
		fit_kestrel()
		choices.Belt.disabled=body_select.selected==1 or gear.get("Armor","")=="Kestrel" or gear.get("Torso") in ["HartCoat","EverydayLinen","WorkLinen"]
	if slot=="Helmet" and was_hat!=(gear[slot]=="WayfarerHat"):
		if not face_view:frame("Front")
	if slot=="Torso" and gear.Torso in ["SylvanTunic","BasicTunic","LinenDress","WizardRobe","HartCoat","EverydayLinen","WorkLinen"] and gear.get("Belt",""):choose(0,"Belt")
	if slot in ["Torso","Armor"]:
		var scale_set=gear.get("Armor","")=="ScaleMail"
		choices.Tabard.disabled=gear.Torso not in ["Harness","StuddedHarness"]
		var hart=gear.Torso=="HartCoat"
		choices.Tassets.disabled=choices.Tabard.disabled and not scale_set and not hart
		for i in range(1,spec.slots.Tassets.size()):
			var id=spec.slots.Tassets[i]
			choices.Tassets.set_item_disabled(i,(id=="ScaleTassets")!=scale_set or (id=="HartGuards")!=hart)
		if gear.get("Tassets","") and not scale_set and (gear.Tassets=="HartGuards")!=hart:choose(0,"Tassets")
		if choices.Tabard.disabled and gear.get("Tabard",""): choose(0,"Tabard")
		if choices.Tassets.disabled and gear.get("Tassets",""): choose(0,"Tassets")
	if player and slot in ["Cape","Torso"]:
		# Sample the animated skeleton before computing cloth contacts.
		player.process_priority=-1 if gear.get("Cape","") in ["Mantle","SylvanCloak"] or gear.get("Torso","")=="LinenDress" or (body_select.selected==1 and (gear.get("Cape","")!="" or gear.get("Torso","")=="WizardRobe")) else 0
	choices[slot].select(index)
	for id in spec.slots[slot]:
		if id and id!="ScaleTassets" and not mail.LABELS.has(id): parts[id].visible = gear[slot]==id
	if slot=="Armor" and was_mail!=mail.LABELS.has(gear.Armor):switch_motion()
	
	if slot=="Torso" and was_long!=(gear.Torso in ["LinenDress","WizardRobe","EverydayLinen","WorkLinen"]):
		hem_motion.clear()
		switch_motion()
	parts.FieldTailoring.visible=gear.get("Torso")=="FieldBlouse"
	if slot in ["Torso","Legs"] and gear.get("Legs",""):
		parts[gear.Legs].visible=gear.get("Torso") not in ["LinenDress","WizardRobe"]
	if gear.has("Boots"):
		parts.UnderBoot.visible=gear.get("Legs")=="Gathered" and gear.Boots=="Boots"
		parts.Boots.visible=gear.Boots=="Boots" and not parts.UnderBoot.visible
	if gear.get("Hair",""): parts[gear.Hair].visible = true
	fit_hair()
	sync_head()
	var shape = parts.Auburn.find_blend_shape_by_name("NoCape")
	if shape>=0: parts.Auburn.set_blend_shape_value(shape,0.0 if gear.get("Cape","") else 1.0)
	refresh_dyes()
	zones_dirty=true

func refresh_dyes():
	for key in dyes:
		dyes[key][0].visible = key not in ["Skin","Eyes","Hair","Lips","Ponytail"] and (key!='Sword grip' or parts.Sword==sword_models[0].Sword) and (key!="Base top" or (body_select.selected==0 and gear.get("Armor","")!="Kestrel")) and (key!="Sylvan belt" or gear.get("Armor","")!="Kestrel") and dyes[key][3].any(func(k): return parts[k.get_slice(".",0)].visible)

func equip(key):
	var natural=key=="BriarLinen"
	if natural:key="Briar"
	dress_slits=key=="SlitDress"
	if dress_slits:key="Dress"
	if key in ["Briar","Basic","Field","Dress"] and body_select.selected==1:return
	if key=="Wizard" and body_select.selected==1:beard_style=1
	if key=="Sylvan" and dyes.Skin[1].color.is_equal_approx(Color("ebaf87")):
		paint(Color("d89a72"),"Skin")
	for slot in choices:
		var options = spec.slots[slot]
		var id = options[1] if key=="Base" and slot not in ["Torso","Hair","Cape","Tassets","Tabard","Helmet","Belt","Armor"] else options[0]
		var selected = spec.get(key.to_lower(),{}).get(slot,id)
		if slot=="Hair" and key in ["Wizard","Dress","Field","Basic","Leather","Hart","EverydayLinen","WorkLinen","Studded","Brigandine"]: selected=gear.get("Hair","Hair")
		elif slot=="Hair" and body_select.selected==1: selected="Crop"
		choose(options.find(selected),slot)
	if key=="Briar":
		for channel in ["Briar top","Briar skirt"]:
			paint(Color("d6c9ab" if channel=="Briar top" else "c5ae8e") if natural else dyes[channel][2],channel)
	notice.text = ""

# Shared, mipmapped complexion grain. Keep all dye values editable.
static var skin_grain:Texture2D
static var hair_grain:Texture2D
func finish_skin(mat):
	if skin_grain==null:
		var image=Image.create(128,128,false,Image.FORMAT_RGB8)
		var gen=RandomNumberGenerator.new()
		gen.seed=39241
		for y in 128:
			for x in 128:
				var u=TAU*x/128.
				var v=TAU*y/128.
				var warmth=.5+.22*sin(u+2.*v)+.16*sin(4.*u-3.*v)+.12*cos(7.*u+5.*v)
				var pore=gen.randf_range(-.023,.023)
				image.set_pixel(x,y,Color(.975+pore,.98-.045*warmth+pore,.975-.056*warmth+pore))
		image.generate_mipmaps()
		skin_grain=ImageTexture.create_from_image(image)
	if mat.albedo_texture==null:
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3.ONE*5.
		mat.albedo_texture=skin_grain
	mat.roughness=.69
	mat.metallic_specular=.27

func finish_hair(mat):
	# The separately skinned braids use their original standard materials.
	if hair_grain==null:
		var image=Image.create(128,64,false,Image.FORMAT_RGB8)
		for y in 64:
			for x in 128:
				var phase=TAU*x/128.+.03*sin(TAU*y/64.)
				var value=.925+.042*sin(13.*phase)+.028*cos(31.*phase)
				image.set_pixel(x,y,Color(value,value,value))
		image.generate_mipmaps()
		hair_grain=ImageTexture.create_from_image(image)
	if mat.albedo_texture==null:
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3(6.,.9,6.)
		mat.albedo_texture=hair_grain
	mat.roughness=.59
	mat.metallic_specular=.34

func paint(color,key):
	var entry = dyes[key]
	entry[1].color = color
	if key=="Hair" and dyes.has("Ponytail"):paint(color,"Ponytail")
	var ref = entry[2].srgb_to_linear()
	for id in entry[3]:
		var original = surfaces[id][1]
		if key=="Skin":finish_skin(surfaces[id][0])
		var c = original.srgb_to_linear()
		var ratio = (c.r+c.g+c.b)/maxf(0.0001,ref.r+ref.g+ref.b)
		var result = (color.srgb_to_linear()*ratio).linear_to_srgb()
		result.a = original.a
		surfaces[id][0].albedo_color = original if color.is_equal_approx(entry[2]) else result
		if id in ["SylvanTunic.Forest","SylvanTunic.Madder"]:
			sylvan_wool.set_shader_parameter("wool" if id.ends_with("Forest") else "madder",surfaces[id][0].albedo_color)
		if id in ["EverydayLinen.Flax","WorkLinen.Flax"]:
			everyday_material.set_shader_parameter("dye",surfaces[id][0].albedo_color)
		if id=="BasicTunic.Sage" and linen_material:
			linen_material.set_shader_parameter("dye",surfaces[id][0].albedo_color)

	recolor()

func frame(label):
	face_view = label=="Face"
	actor.rotation.y = PI if label=="Back" else 0.0
	model_zoom=1.
	model_pan=Vector2.ZERO
	update_model_camera()

func orbit(event):
	var span:float=maxf(outline_view.size.y,1.)
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			actor.rotate_y(event.relative.x*.012)
		elif event.button_mask & (MOUSE_BUTTON_MASK_RIGHT|MOUSE_BUTTON_MASK_MIDDLE):
			model_pan+=Vector2(-event.relative.x,event.relative.y)*(camera.size/span)
			update_model_camera()
	if event is InputEventMouseButton and event.pressed:
		if event.double_click and event.button_index==MOUSE_BUTTON_LEFT:
			model_zoom=1.
			model_pan=Vector2.ZERO
			update_model_camera()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var anchor:Vector2=(event.position-outline_view.size*.5)*Vector2(1,-1)/span
			var before=camera.size
			model_zoom=clampf(model_zoom*pow(.87,1 if event.button_index==4 else -1),.22 if face_view else .11,2.5)
			update_model_camera()
			model_pan+=anchor*(before-camera.size)
			update_model_camera()

# Derive garment variants once, retaining the source phase and foot contacts.
func garment_clip(source:String)->String:
	var key="Long/"+source
	if player.has_animation(key):return key
	if not player.has_animation_library("Long"):
		player.add_animation_library("Long",AnimationLibrary.new())
	var base=player.get_animation(source)
	var rest=player.get_animation("MaleStand" if source.begins_with("Male") else "Stand")
	var gait=source.trim_prefix("Male")
	var result=base.duplicate()
	var combat=source.ends_with("Combat")
	var ratio={"Combat":.56,"Walk":.80,"Jog":.68,"Run":.56}[gait]
	var pelvis=-1
	for i in result.get_track_count():
		var path=result.track_get_path(i)
		if not path.get_subname_count():continue
		var bone=String(path.get_subname(0))
		if result.track_get_type(i)==Animation.TYPE_POSITION_3D and bone=="Hips":pelvis=i
		if result.track_get_type(i)!=Animation.TYPE_ROTATION_3D:continue
		var track=rest.find_track(path,Animation.TYPE_ROTATION_3D)
		if track<0:continue
		var amount=ratio
		if bone.begins_with("UpperLeg") or bone.begins_with("LowerLeg") or bone.begins_with("Ankle") or bone.begins_with("Ball") or bone=="Hips":
			amount=ratio
			if gait=="Run" and bone.begins_with("LowerLeg"):amount=.47
		elif combat:continue
		elif bone.begins_with("Spine") or bone.begins_with("Neck") or bone=="Head":amount=lerpf(ratio,1.,.22)
		elif bone.begins_with("Shoulder") or bone.begins_with("Elbow"):amount=lerpf(ratio,1.,.38)
		else:continue
		var neutral=rest.rotation_track_interpolate(track,0.)
		for k in result.track_get_key_count(i):
			result.track_set_key_value(i,k,neutral.slerp(base.track_get_key_value(i,k),amount))
	if pelvis>=0:
		var sk=parts.Head.get_parent()
		var chains=[]
		for side in ["_L","_R"]:
			var chain=[]
			for joint in ["Hips","UpperLeg"+side,"LowerLeg"+side,"Ankle"+side,"Ball"+side]:
				var id=sk.find_bone(joint)
				var path=NodePath(String(base.track_get_path(pelvis)).get_slice(":",0)+":"+joint)
				chain.append([base.find_track(path,Animation.TYPE_ROTATION_3D),sk.get_bone_rest(id)])
			chains.append(chain)
		for k in result.track_get_key_count(pelvis):
			var t=base.track_get_key_time(pelvis,k)
			var p=base.track_get_key_value(pelvis,k)
			p.y= minf(95.,p.y+leg_depth(base,chains,t)-leg_depth(result,chains,t))
			result.track_set_key_value(pelvis,k,p)
	result.loop_mode=Animation.LOOP_LINEAR
	player.get_animation_library("Long").add_animation(source,result)
	return key

func leg_depth(clip,chains,t)->float:
	var bottom=INF
	for chain in chains:
		var basis=Basis.IDENTITY
		var point=Vector3.ZERO
		for j in chain.size():
			var link=chain[j]
			if j>0:point+=basis*link[1].origin
			if j>=3:bottom=minf(bottom,point.y-(5. if j==3 else 2.))
			basis*=Basis(clip.rotation_track_interpolate(link[0],t)) if link[0]>=0 else link[1].basis
	return bottom

func play(index, blend_time=0.12):
	if portrait_paused and body_select.selected==1 and male_face>0:return
	pose.select(index)
	var action_name = pose.get_item_text(index)
	var clip = ("Male" if body_select.selected==1 else "") + action_name
	var dressed=(gear.get("Torso") in ["LinenDress","WizardRobe","EverydayLinen","WorkLinen"] or mail.LABELS.has(gear.get("Armor",""))) and index in [0,2,3,4]
	if dressed:clip=garment_clip(clip)
	player.get_animation(clip).loop_mode = Animation.LOOP_NONE if action_name=="Death" else Animation.LOOP_LINEAR
	player.play(clip,blend_time,1.09 if dressed and index in [2,3] else 1.)

func switch_motion():
	if portrait_paused and body_select.selected==1 and male_face>0:return
	if player.assigned_animation.is_empty(): return
	var running = player.is_playing()
	var phase = player.current_animation_position / maxf(player.current_animation_length,0.001)
	play(pose.selected,0.0)
	player.seek(phase * player.current_animation_length,true)
	if not running: player.pause()

func toggle():
	if portrait_paused:return
	if player.is_playing(): player.pause()
	elif player.assigned_animation: player.play()
	else: play(pose.selected)

const Profile=preload("res://creator/character_profile.gd")
func character_profile():
	var colors = {}
	for key in dyes: colors[key] = "#"+dyes[key][1].color.to_html(false)
	return Profile.capture({"tartan":tartan_button.button_pressed,"dress_slits":dress_slits,"beard":beard_style==1,"beard_style":beard_style,"zones":zones,"male_face":male_face,"vale":vale,"elf_face":elf_face,"guard_face":guard_face,"honey_face":honey_face,"liv_face":liv_face,"imported_face":imported_face,"portrait":modern,"cut":cut,"id":spec.id,"body":body_select.get_item_text(body_select.selected),"name":title.text,"gear":gear,"colors":colors})

func save_character(path=SAVE):
	var file = FileAccess.open(path,FileAccess.WRITE)
	if not file:
		notice.text = "Could not open save file."
		return
	file.store_string(JSON.stringify(character_profile()))
	file.close()
	notice.text = "Saved locally \u2022 "+title.text

const RETIRED={"Torso":"Torso","Cuirass":"Torso","Surcoat":"Torso","Greaves":"Legs","Hauberk":"Legs","Gauntlets":"Gloves","Sabatons":"Boots","SilverBoots":"Boots","Heater":"Shield"}
func load_character(path=SAVE):

	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	notice.text = "No compatible character saved."
	apply_character_profile(data)

func apply_character_profile(input) -> bool:
	var data=Profile.resolve(input,spec,choices.keys(),RETIRED)
	if data.is_empty():return false
	var saved=data.get("zones",[])
	for sex in 2:
		zones[sex].clear()
		if saved is Array and saved.size()>sex and saved[sex] is Dictionary:
			if sex==0:
				zones[0]=FemaleBody.migrate(saved[0])
				continue
			zones[1]=MaleBody.migrate(saved[1])
	beard_style=int(data.get("beard_style",1 if data.get("beard",false)==true else 0))
	if not BEARDS.has(beard_style):beard_style=0
	tartan_button.set_pressed_no_signal(data.get("tartan",false)==true)
	dress_slits=data.get("dress_slits",false)==true
	male_face=int(data.get("male_face",DEFAULT_MALE_HEAD))
	if not MALE_HEADS.has(male_face):male_face=DEFAULT_MALE_HEAD
	# Read both historical flag-based and numeric IDs without recoloring Liv.
	var face=int(data.get("imported_face",-1))
	if not FEMALE_HEADS.has(face):
		face=5 if data.get("liv_face",false)==true else 4 if data.get("honey_face",false)==true else DEFAULT_FEMALE_HEAD
	set_female_head(face)
	modern=true # Migrate legacy heads to the fitted portrait.
	cut=int(data.get("cut",-2))
	switch_body(1 if data.get("body")=="Male" else 0,false)
	for slot in choices: choose(spec.slots[slot].find(data.gear[slot]),slot)
	# The armor slot follows Tassets in the serialized slot order.
	if gear.Armor=="ScaleMail":choose(spec.slots.Tassets.find(data.gear.Tassets),"Tassets")
	for key in dyes:
		if key=="Ponytail":continue
		var col=Color.from_string(str(data.colors.get(key,"")),dyes[key][2])
		if key in PALETTES and col.to_html(false) not in PALETTES[key]:
			var best=100.0
			var target=Vector3(col.r,col.g,col.b)
			for code in PALETTES[key]:
				var candidate=Color(code)
				var distance=target.distance_squared_to(Vector3(candidate.r,candidate.g,candidate.b))
				if distance<best:
					best=distance
					col=candidate
		paint(col,key)
	sync_head()
	title.text = str(data.get("name",spec.name))
	notice.text = "Loaded \u2022 "+title.text
	return true

const LIP_NAMES=["Natural","Soft peach","Dusty rose","Warm nude","Terracotta","Rosewood","Mauve","Berry","Oxblood","Cocoa"]
var lip_label:Label
const PALETTES = {
 "Lips":["ad625c","df947d","c87780","b77861","b5543e","9a474b","96566c","853253","752d34","693d34"],
 "Skin":["eccdc6","ffe0c6","f6c7a4","ebaf87","d89a72","bf825d","a76a49","8c543a","70432e","563123","40251e"],
 "Eyes":["32231e","573828","80573a","977038","747344","406349","537772","607585","42618a","789bae"],
 "Hair":["211b1a","392520","563429","784731","983f24","b96736","ad8254","c07a3d","dfb574","998d80","ddd8cd"]}
var library
var atlas
var pages={}
var tabs={}
var swatches={}
var portrait
var locks
var socket
var hair_label
var head_label
var preview_dye=Color.TRANSPARENT
# Retain saved IDs and atlas coordinates even when a portrait is retired.
# These are the fitted Meshy heads and Tripo styles available to players.
const MALE_HEADS={3:"Austrian",4:"Chiseled"}
const MALE_CUTS={14:"Austrian sweep",15:"Chiseled sweep"}
const DEFAULT_MALE_HEAD=3
const DEFAULT_FEMALE_HEAD=6
const DEFAULT_CUTS=[20,14]
const FEMALE_HEADS={6:"H01  Erin",4:"H02  Honey",5:"H03  Liv",7:"H04  Guard M",8:"H05  Crown"}
const FEMALE_CUTS={20:"C01  Erin",18:"C02  Honey bob",19:"C03  Liv waves",21:"C04  Guard bob",22:"C05  Braided crown"}
var imported_face=6
var active_body=0
var body_cuts=DEFAULT_CUTS.duplicate()
var cut=20
var modern=true
var male_face=DEFAULT_MALE_HEAD
var portrait_paused=false
var resume_motion=false
var motion_button
var vale=false
var elf_face=false
var liv_face=false
var honey_face=false
var honey_style=preload("res://creator/honey_style.gd").new()
var guard_face=false
var guard_style=preload("res://creator/guard_style.gd").new()
var current=-1
var last_cut=-99
var briar_button
var field_button
var basic_button

var head_colors=[]
var hair_colors=[]
var ready_ui=false

func box(fill,line,width=1):
	var x=StyleBoxFlat.new()
	x.bg_color=Color(fill)
	x.border_color=Color(line)
	x.set_border_width_all(width)
	x.set_corner_radius_all(3)
	x.content_margin_left=8
	x.content_margin_right=8
	x.content_margin_top=5
	x.content_margin_bottom=5
	return x

func show_page(key):
	if key=="Body" and face_view:frame("Front")
	for id in pages:
		pages[id].visible=id==key
		tabs[id].button_pressed=id==key

func heading(parent,label):
	add(parent,HSeparator.new())
	return caption(parent,label,true)

func palette(parent,key):
	var label=heading(parent,{"Hair":"HAIR COLOR","Eyes":"EYE COLOR","Skin":"SKIN TONE","Lips":"LIP COLOR"}[key])
	if key=="Lips":lip_label=label
	var row=add(parent,HBoxContainer.new())
	swatches[key]=[]
	for code in PALETTES[key]:
		var b=action(row,"",paint.bind(Color(code),key))
		b.custom_minimum_size=Vector2(34,35)
		b.tooltip_text=LIP_NAMES[swatches[key].size()] if key=="Lips" else key+"  "+str(swatches[key].size()+1)
		if key=="Skin" and code==PALETTES.Skin[0]:b.tooltip_text="Porcelain"
		swatches[key].append(b)
		for state in ["normal","hover","pressed","focus"]:
			b.add_theme_stylebox_override(state,box(code,"f5dfaa" if state!="normal" else "43505a",2))

# The first swatch restores the face's authored pigments, including on older saves.
func lip_tint() -> Color:
	var color:Color=dyes.Lips[1].color
	if color.to_html(false)==PALETTES.Lips[0]:return Color.TRANSPARENT
	return color

func recolor():
	if not ready_ui:return
	if preview_dye!=dyes.Hair[1].color:
		preview_dye=dyes.Hair[1].color
		# Match the lit portrait on the darker, neutral thumbnail renders.
		var preview_tint=preview_dye.lightened(.085)*1.72
		preview_tint.a=1.0
		for b in strips[1].by_body[0].values()+strips[1].by_body[1].values()+[strips[2].by_body[1][2]]:
			for state in ["normal","hover","pressed","hover_pressed","focus"]:
				b.add_theme_color_override("icon_"+state+"_color",preview_tint)
	for key in PALETTES:
		for i in swatches[key].size():
			var selected=dyes[key][1].color.to_html(false)==PALETTES[key][i]
			if selected and key=="Lips":lip_label.text="LIP COLOR   ·   "+LIP_NAMES[i]
			var b=swatches[key][i]
			b.text="\u2713" if selected else ""
			b.add_theme_color_override("font_color",Color.BLACK if Color(PALETTES[key][i]).get_luminance()>.45 else Color.WHITE)
			b.add_theme_stylebox_override("normal",box(PALETTES[key][i],"ffe2a0" if selected else "42505d",3 if selected else 1))
	guard_style.colors(self)
	honey_style.colors(self)
	if facial_hair.mesh:facial_hair.mesh.surface_get_material(0).set_shader_parameter("tint",dyes.Hair[1].color)
	var lips=lip_tint()
	for item in head_colors:
		var mat=item[0]
		var key=item[1]
		var skin=dyes.Skin[1].color
		if key=="iris":mat.albedo_color=dyes.Eyes[1].color
		elif key=="brow":mat.albedo_color=dyes.Hair[1].color.darkened(.38)
		elif key=="skin" or key.begins_with("Jaw tone"):mat.albedo_color=skin.darkened(.1 if key!="skin" else 0)
		elif key in ["lip","lower"]:
			var shade=Color(.86,.55,.59)
			if current==1:shade=Color(.80,.71,.74) if key=="lip" else Color(.90,.78,.79)
			if current==4:shade=Color(.82,.66,.69) if key=="lip" else Color(.92,.71,.74)
			var base=skin*shade
			if lips.a>0.0:
				var value=(.76+.24*skin.r)*(.89 if key=="lip" else 1.0)
				base=base.lerp(lips*Color(value,value,value),.90)
			mat.albedo_color=base
	for tone in ["Root","Silk","Light"]:
		var tint=dyes.Hair[1].color
		surfaces["BriarPony."+tone][0].albedo_color=tint.darkened(.24) if tone=="Root" else (tint.lightened(.14) if tone=="Light" else tint)
	surfaces["FieldSideBraid.Dark"][0].albedo_color=dyes.Hair[1].color.darkened(.20)
	surfaces["FieldSideBraid.Gloss"][0].albedo_color=dyes.Hair[1].color
	for i in hair_colors.size():
		var shade=dyes.Hair[1].color.darkened([.0,.12,.23][i%3])
		hair_colors[i].set_shader_parameter("tint",shade)

func select_cut(index):
	cut=index
	sync_head()

# Matching bind-space and Head socket transforms keep the face, eyes and hair together.
# Calibrated on bare soles to crown, divided by chin to crown, in the neutral pose.
const PORTRAIT_CENTER = Vector3(0,1.708,.024)
const PORTRAIT_SCALE = [[1.030,1.040,1.030,1.030,1.030,1.030,1.030,1.030,1.030], [.950,.900,.955,.950,.950]]
var portrait_factor := 1.0
var accessory_skins := {}

func fit_head_attachments(sex,choice):
	portrait_factor=PORTRAIT_SCALE[sex][choice]
	var sk=parts.Head.get_parent()
	var rest=actor.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_rest(sk.find_bone("Head"))
	var size=Basis.IDENTITY.scaled(Vector3.ONE*portrait_factor)
	socket.transform=rest.affine_inverse()*Transform3D(size.scaled(Vector3.ONE*1.05),PORTRAIT_CENTER)
	# These pieces use body-space skin binds instead of the portrait socket.
	# Always start with the original resource, including after a profile reload.
	var fit=Transform3D(size,PORTRAIT_CENTER-size*PORTRAIT_CENTER)
	for id in ["RivetHelm","WayfarerHat","BriarPony","FieldSideBraid","SageBeard","SageWaves"]:
		var item=parts[id]
		if not accessory_skins.has(item):accessory_skins[item]=item.skin
		var original=accessory_skins[item]
		var adjusted=original.duplicate()
		for i in original.get_bind_count():
			adjusted.set_bind_pose(i,original.get_bind_pose(i)*fit)
		item.skin=adjusted

var hair_fit=preload("res://creator/hair_fit.gd").new()

func sync_head():
	if not ready_ui:return
	var sex=body_select.selected
	var helm=gear.get("Helmet","") not in ["","WayfarerHat"]
	var wizard_hat=gear.get("Helmet","")=="WayfarerHat"
	if locks.has_meta("under_hat") and locks.get_meta("under_hat")!=wizard_hat:last_cut=-99
	locks.set_meta("under_hat",wizard_hat)
	var cuts=MALE_CUTS if sex else FEMALE_CUTS
	# Validate after switching body. IDs 14 and 15 formerly meant braids on women.
	if cut!=-1 and not cuts.has(cut):cut=DEFAULT_CUTS[sex]
	var choice=male_face if sex else (5 if liv_face else 4 if honey_face else imported_face)
	if current!=sex+choice*2:
		guard_style.clear_face()
		honey_style.skin=null
		if portrait:portrait.queue_free()
		if fitted_head:
			zone_sources.erase(fitted_head)
			fitted_head.queue_free()
		zones_dirty=true
		current=sex+choice*2
		fit_head_attachments(sex,choice)
		last_cut=-99
		head_colors.clear()
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		var head_file={7:"AustriaHead.bin",8:"HoneyHead.bin",10:"LivHead.bin",12:"ErinHead.bin",14:"GuardMeshyHead.bin",9:"ChiseledHead.bin",16:"CrownHead.bin"}[current]
		doc.append_from_buffer(FileAccess.get_file_as_bytes("res://creator/"+head_file),"",state)
		portrait=doc.generate_scene(state)
		socket.add_child(portrait)
		for m in portrait.find_children("*","MeshInstance3D",true,false):
			if sex:preload("res://creator/austria_style.gd").new().fit_face(self,m)
			else:honey_style.fit_face(self,m)
		apply_stature(sex)
	for i in 2:
		sex_buttons[i].set_pressed_no_signal(i==sex)
	sync_strip(strips[0],sex,choice)
	face_buttons=strips[0].buttons
	cut_buttons=strips[1].by_body[sex]
	beard_panel.visible=sex==1
	if sex:sync_strip(strips[2],sex,beard_style)
	beard_label.text="BEARD   ·   "+BEARDS[beard_style]
	parts.SageBeard.visible=sex==1 and beard_style==1
	facial_hair.visible=sex==1 and beard_style==2
	if facial_hair.visible:
		facial_hair.mesh=honey_style.beard_mesh(male_face,cut)
	sync_strip(strips[1],sex,cut)
	displayed_sex=sex
	var head_name=(MALE_HEADS if sex else FEMALE_HEADS).get(choice,"Saved head")
	var cut_name=cuts.get(cut,"Bald")
	head_label.text="HEAD   ·   "+head_name
	hair_label.text="HAIR   ·   "+("Helmet covers hair" if helm and cut>=0 else cut_name)
	if last_cut!=cut:
		last_cut=cut
		hair_colors.clear()
		if guard_style.bob:
			locks.set_surface_override_material(0,null)
			guard_style.bob=null
		loose_motion=false
		locks.mesh=null
		if cut!=-1:honey_style.fit_hair(self)
		if fitted_head and not wizard_hat:
			if locks.mesh:
				if (sex and cut==15) or cut==22:
					locks.mesh=honey_style.fit_short_cut(self,locks.mesh)
				elif current!=7 or cut!=14:
					locks.mesh=hair_fit.fit(self,locks.mesh)
	portrait.visible=modern
	if fitted_head:fitted_head.visible=modern
	parts.Head.visible=not modern
	parts.SageWaves.hide()
	parts.FieldSideBraid.hide()
	parts.BriarPony.hide()
	locks.visible=cut!=-1 and not helm
	choices.Hair.hide()
	if gear.get("Hair",""):parts[gear.Hair].visible=false
	recolor()

var sylvan_wool: ShaderMaterial
func sylvan_map(key):
	var img=Image.new()
	img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://creator/Sylvan"+key+".bin"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func setup_sylvan_wool():
	var trim=StandardMaterial3D.new()
	trim.albedo_color=Color("91352b")
	surfaces["SylvanTunic.Madder"]=[trim,trim.albedo_color]
	sylvan_wool=ShaderMaterial.new()
	sylvan_wool.shader=Shader.new()
	sylvan_wool.shader.code="""
shader_type spatial;
render_mode cull_disabled;

uniform vec3 lag_z;
uniform vec4 wool : source_color;
uniform vec4 madder : source_color;
uniform sampler2D wool_grain : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D border : filter_linear_mipmap, repeat_enable;
void vertex(){
	bool sleeve=UV.y<-.5;
	if(sleeve)UV.y=-1.-UV.y;
	float edge=1.-smoothstep(0.,sleeve ? .30 : .27,UV.y);
	float span=sleeve ? .30 : .27;
	float drag=sleeve ? (UV.x>1.5 ? lag_z.y : lag_z.x) : lag_z.z*.16;
	// Swing around the attachment rather than lengthening the panel.
	float swing=drag*edge*(sleeve ? .25 : 1.);
	vec3 offset=vec3(0.,span-sqrt(max(0.,span*span-swing*swing)),swing);
	VERTEX+=inverse(mat3(MODEL_MATRIX))*offset;
}
void fragment(){
	vec3 thread=texture(border,vec2(UV.x*14.,clamp(UV.y/.034,0.01,.99))).rgb;
	float fiber=texture(wool_grain,UV*vec2(3.,3.6)).r;
	ALBEDO=mix(wool.rgb*fiber,madder.rgb*(.48+thread.g*1.32),thread.r*(1.-smoothstep(.028,.034,UV.y)));
	ROUGHNESS=.89;
}
"""
	# One repeating embroidered leaf, with two narrow stitched borders.
	var tile=Image.create(128,64,false,Image.FORMAT_RGB8)
	for y in 64:
		for x in 128:
			var u=x/128.
			var v=y/64.
			var wave=sin(TAU*u)
			var leaf=absf(absf(v-.43)-.21*absf(wave))
			var seam=absf(v-.12)<.025 or absf(v-.76)<.025
			var light=.94 if leaf<.04 or seam else (.13 if leaf<.08 else .43)
			var mask=1.-smoothstep(.83,.89,v+.045*cos(2.*TAU*u))
			tile.set_pixel(x,y,Color(mask,light,0))
	tile.generate_mipmaps()
	sylvan_wool.set_shader_parameter("border",ImageTexture.create_from_image(tile))
	sylvan_wool.set_shader_parameter("madder",trim.albedo_color)

var linen_material: ShaderMaterial
var everyday_material: ShaderMaterial
func setup_linen():
	var image=Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(library.linen_weave))!=OK:
		push_warning("Linen weave unavailable")
		return
	image.generate_mipmaps()
	linen_material=ShaderMaterial.new()
	linen_material.shader=Shader.new()
	linen_material.shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap;
uniform vec4 dye : source_color;
void fragment(){
	vec3 f=texture(weave,UV).rgb-.5;
	float detail=1.-smoothstep(1.6,3.8,length(VERTEX));
	vec3 n=normalize(NORMAL);
	vec3 t=normalize(cross(n,abs(n.y)>.99 ? vec3(1.,0.,0.) : vec3(0.,1.,0.)));
	float grazing=pow(clamp(1.-abs(dot(n,VIEW)),0.,1.),3.);
	float belt=(UV2.y-1.101)/.033;
	float contact=UV2.x*(1.-.28*exp(-belt*belt));
	ALBEDO=dye.rgb*(1.+f.r*.82*detail)*contact+vec3(.13,.115,.095)*grazing;
	ROUGHNESS=.79+f.r*.31*detail;
	NORMAL=normalize(n+(f.g*t+f.b*cross(n,t))*.31*detail);
}
"""
	linen_material.set_shader_parameter("weave",ImageTexture.create_from_image(image))

func setup_basics():
	library=JSON.parse_string(FileAccess.get_file_as_string("res://creator/portraits.json"))
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	doc.append_from_buffer(Marshalls.base64_to_raw(library.clothes),"",state)
	var root=doc.generate_scene(state)
	setup_linen()
	var tunic_doc=GLTFDocument.new()
	var tunic_state=GLTFState.new()
	tunic_doc.append_from_buffer(Marshalls.base64_to_raw(library.everyday),"",tunic_state)
	root.add_child(tunic_doc.generate_scene(tunic_state))
	spec.slots.Tassets.append("ScaleTassets")
	spec.labels["ScaleTassets"]="Scale mail · Three guards"
	spec.slots.Armor=["","Kestrel"]
	spec.slots.Armor.append_array(mail.LABELS.keys())
	spec.labels.merge(mail.LABELS)
	spec.labels["Kestrel"]="Kestrel leather corset"

	spec.channels.append_array([["Corset leather",["Kestrel.HidePanel"]],["Raised leather",["Kestrel.Oxblood"]]])
	spec.slots.Torso.append("BasicTunic")
	spec.maleParts.append("BasicTunic")
	spec.labels["BasicTunic"]="Laced Linen Tunic"
	spec.channels.append_array([["Laced linen",["BasicTunic.Sage","BasicTunic.Selvedge"]],["Tunic belt",["BasicTunic.Hide"]]])
	parts.BaseTorso.visible=false
	parts.BaseLegs.visible=false
	parts.Feet.visible=false
	setup_sylvan_wool()
	spec.sylvan={"Torso":"SylvanTunic","Boots":"SylvanBoots","Legs":"BaseLegs","Cape":"SylvanCloak","Sword":"","Shield":"","Pouches":"","Gloves":"HideGloves"}
	for id in ["SylvanTunic","SylvanBoots"]:
		spec.maleParts.append(id)
	spec.slots.Torso.append("SylvanTunic")
	spec.slots.Boots.append("SylvanBoots")
	spec.slots.Cape.append("SylvanCloak")
	spec.labels.merge({"SylvanTunic":"Sylvan wool tunic","SylvanBoots":"Sylvan folded boots","SylvanCloak":"Sylvan shoulder cloak"})
	spec.channels.append_array([["Sylvan belt",["SylvanTunic.Belt"]],["Sylvan wool",["SylvanTunic.Forest"]],["Sylvan trim",["SylvanTunic.Madder","SylvanTunic.Collar"]],["Sylvan boots",["SylvanBoots.Leather","SylvanBoots.Cuff"]]])
	for id in ["Kestrel","SylvanTunic","BaseTorso","BaseLegs","Feet","WizardRobe","MaleWizardRobe","LinenDress","WayfarerHat","MaleWayfarerHat","SageBeard","SageWaves","BriarTop","BriarSkirt","BriarPony"]:
		var doc_top=GLTFDocument.new()
		var state_top=GLTFState.new()
		doc_top.append_from_buffer(FileAccess.get_file_as_bytes("res://creator/"+id+".bin"),"",state_top)
		root.add_child(doc_top.generate_scene(state_top))
	long_cloth=preload("res://creator/long_cloth.gd").new(self)
	spec.slots.Helmet.append("WayfarerHat")
	spec.maleParts.append("WayfarerHat")
	spec.labels["WayfarerHat"]="Wizard Hat"
	parts.ArcaneMantle=preload("res://creator/mantle.gd").new()
	actor.add_child(parts.ArcaneMantle)
	travel_cloak=preload("res://creator/standard_mantle.gd").new()
	travel_cloak.visible=false
	actor.add_child(travel_cloak)
	parts.SylvanCloak=preload("res://creator/standard_mantle.gd").new()
	parts.SylvanCloak.sylvan=true
	parts.SylvanCloak.wool.albedo_color=Color("494835")
	parts.SylvanCloak.wool.albedo_texture=sylvan_map("Wool")
	sylvan_wool.set_shader_parameter("wool_grain",parts.SylvanCloak.wool.albedo_texture)
	parts.SylvanCloak.visible=false
	actor.add_child(parts.SylvanCloak)
	surfaces["SylvanCloak.Wool"]=[parts.SylvanCloak.wool,parts.SylvanCloak.wool.albedo_color]
	spec.channels.append(["Sylvan cloak",["SylvanCloak.Wool"]])
	spec.slots.Cape.append("ArcaneMantle")
	spec.labels["ArcaneMantle"]="Clasped Wizard Cloak"
	spec.channels.append_array([["Hat felt",["WayfarerHat.Felt"]],["Wizard cloak",["ArcaneMantle.Wool"]]])
	surfaces["ArcaneMantle.Wool"]=[parts.ArcaneMantle.wool,parts.ArcaneMantle.wool.albedo_color]
	spec.slots.Torso.append("WizardRobe")
	spec.maleParts.append("WizardRobe")
	spec.labels["WizardRobe"]="Wizard Robe"
	spec.channels.append_array([["Robe linen",["WizardRobe.Sage"]],["Robe facing",["WizardRobe.Selvedge"]]])
	for id in ["WizardRobe","LinenDress"]:
		spec["wizard" if id=="WizardRobe" else "dress"]={"Torso":id,"Legs":"Legs","Belt":"","Gloves":"Hands","Boots":"Boots","Sword":"","Shield":"","Pouches":"","Cape":"","Tassets":"","Tabard":"","Helmet":""}
	spec.wizard.Cape="ArcaneMantle"
	spec.wizard.Helmet="WayfarerHat"
	spec.slots.Torso.append("LinenDress")
	spec.labels["LinenDress"]="Women's Linen Dress"
	spec.channels.append_array([["Dress linen",["LinenDress.Sage"]],["Dress trim and sash",["LinenDress.Selvedge"]]])
	spec.slots.Torso.append("Blouse")
	spec.slots.Legs.append("Gathered")
	spec.slots.Belt=["","SashBelt"]
	spec.labels.merge({"Blouse":"Lace-up shirt","Gathered":"Open-hem trousers","SashBelt":"Crossed leather belt"},true)
	spec.basic={"Torso":"Blouse","Legs":"Gathered","Belt":"SashBelt","Gloves":"Hands","Boots":"Boots","Sword":"","Shield":"","Pouches":"","Cape":"","Tassets":"","Tabard":"","Helmet":""}
	
	var field_doc=GLTFDocument.new()
	var field_state=GLTFState.new()
	field_doc.append_from_buffer(Marshalls.base64_to_raw(library.field),"",field_state)
	root.add_child(field_doc.generate_scene(field_state))
	spec.slots.Torso.append("BriarTop")
	spec.slots.Legs.append("BriarSkirt")
	spec.labels.merge({"BriarTop":"Briar crossover top","BriarSkirt":"Briar gathered skirt"})
	spec.briar=spec.basic.duplicate()
	spec.briar.merge({"Torso":"BriarTop","Legs":"BriarSkirt","Belt":""},true)
	spec.channels.append_array([["Briar top",["BriarTop.Briar","BriarTop.Piping"]],["Briar skirt",["BriarSkirt.Flounce","BriarSkirt.Binding"]]])
	spec.field=spec.basic.duplicate()
	for slot in ["Torso","Legs","Belt","Boots"]:
		var id={"Torso":"FieldBlouse","Legs":"FieldGathered","Belt":"FieldWaist","Boots":"FieldHighBoots"}[slot]
		spec.slots[slot].append(id)
		spec.field[slot]=id
	spec.labels.merge({"FieldBlouse":"Blouse and embroidered bodice","FieldGathered":"Gathered trousers","FieldWaist":"Double belt","FieldHighBoots":"Tall button boots"})
	spec.channels.append_array([["Blouse",["FieldBlouse.Ivory","FieldTailoring.Ivory","FieldTailoring.Fold"]],["Bodice",["FieldTailoring.Velvet","FieldBlouse.Velvet"]],["Embroidery",["FieldTailoring.Floral"]],["Trousers",["FieldGathered.Moss","FieldWaist.Moss"]],["Double belt",["FieldWaist.Belt"]],["Tall boots",["FieldHighBoots.Boot","FieldHighBoots.Dark"]]])
	for m in root.find_children("*","MeshInstance3D",true,false):
		var slot=m.name.trim_prefix("Male")
		var sex=int(m.name.begins_with("Male"))
		var sk=parts.Head.get_parent()
		var source_sk=m.get_parent()
		m.skin=m.skin.duplicate()
		for i in m.skin.get_bind_count():
			var bone=m.skin.get_bind_bone(i)
			if bone>=0:m.skin.set_bind_name(i,source_sk.get_bone_name(bone))
		m.owner=null
		m.reparent(sk,false)
		m.skeleton=NodePath("..")
		m.visible=false
		variants[sex][slot]=m
		if not sex:parts[slot]=m
		for k in m.mesh.get_surface_count():
			var mat=m.mesh.surface_get_material(k)
			var id=slot+"."+mat.resource_name
			if slot=="UnderBoot":id="Boots."+mat.resource_name
			if mat.resource_name=="face":id="Head.face"
			if id=="SylvanTunic.Forest":mat.albedo_color=parts.SylvanCloak.wool.albedo_color
			if not surfaces.has(id):surfaces[id]=[mat,mat.albedo_color]
			if id.begins_with("SylvanBoots.") and mat.resource_name in ["Leather","Cuff"] and surfaces[id][0]==mat:
				mat.albedo_texture=sylvan_map(mat.resource_name+"Fiber")
				mat.roughness_texture=sylvan_map(mat.resource_name+"Rough")
				mat.roughness=1.
				mat.normal_enabled=true
				mat.normal_texture=sylvan_map(mat.resource_name+"Normal")
				mat.normal_scale=.72
			if id in ["BriarTop.Briar","BriarSkirt.Flounce"]:
				var maps=[]
				for suffix in ["Fiber","Normal","Rough"]:
					var img=Image.new()
					img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://creator/"+mat.resource_name+suffix+".bin"))
					img.generate_mipmaps()
					maps.append(ImageTexture.create_from_image(img))
				mat.albedo_texture=maps[0]
				mat.normal_enabled=true
				mat.normal_texture=maps[1]
				mat.normal_scale=.74
				mat.roughness_texture=maps[2]
				mat.roughness=1.
			if id=="SylvanTunic.Forest":
				sylvan_wool.set_shader_parameter("wool",surfaces[id][0].albedo_color)
				m.set_surface_override_material(k,sylvan_wool)
			elif id=="BasicTunic.Sage" and linen_material:
				linen_material.set_shader_parameter("dye",surfaces[id][0].albedo_color)
				m.set_surface_override_material(k,linen_material)
			else:
				m.set_surface_override_material(k,surfaces[id][0])
	root.free()
	spec.channels.append_array([["Shirt",["Blouse.Linen","Blouse.Edge"]],["Lacing",["Blouse.Laces"]],["Harem pants",["Gathered.Wine"]],["Waist belt",["SashBelt.Belt","SashBelt.Rim"]]])

func setup_faces(panel):
	var img=Image.new()
	img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://creator/Picker.bin"))
	atlas=ImageTexture.create_from_image(img)
	var heads=Image.new()
	heads.load_png_from_buffer(FileAccess.get_file_as_bytes("res://creator/HeadCards.bin"))
	head_cards=ImageTexture.create_from_image(heads)
	var more=Image.new()
	more.load_png_from_buffer(FileAccess.get_file_as_bytes("res://creator/PortraitCards.bin"))
	portrait_cards=ImageTexture.create_from_image(more)
	var sk=parts.Head.get_parent()
	var anchor=add(sk,BoneAttachment3D.new())
	anchor.bone_name="Head"
	socket=add(anchor,Node3D.new())
	locks=add(socket,MeshInstance3D.new())
	panel.add_theme_constant_override("separation",4)
	head_label=caption(panel,"",true)
	make_strip(panel,0)
	add(panel,HSeparator.new())
	hair_label=caption(panel,"",true)
	make_strip(panel,1)
	beard_panel=add(panel,VBoxContainer.new())
	beard_label=caption(beard_panel,"",true)
	make_strip(beard_panel,2)
	facial_hair=add(socket,MeshInstance3D.new())
	facial_hair.name="ChiseledBeard"
	for key in ["Hair","Eyes","Skin","Lips"]:palette(panel,key)
	ready_ui=true
	sync_head()

# One damped spring per free cuff. Drive it from limb travel in actor space.
# Lengths and pivots are in portrait-local metres. Keep the crown and hair ties still.
var loose_motion=false
var loose_shader:Shader
var hair_swing=Vector2.ZERO
var hair_rate=Vector2.ZERO
var prev_head
var head_velocity=Vector3.ZERO
var hair_drag=0.0
var hair_tied=false

func setup_lock_motion(points,sex):
	reset_lock_motion()
	var length_below=0.0
	for p in points:length_below=maxf(length_below,-p.y)
	loose_motion=length_below>.09
	hair_tied=cut in [8,9,10] if sex==0 else cut==10
	if loose_shader==null:
		loose_shader=Shader.new()
		loose_shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color;
uniform bool rigid_cut=false;
uniform bool sylvan=false;
uniform bool swept=false;

uniform vec3 cape_pin;
uniform vec3 cape_axis;
uniform vec3 cape_down;
varying vec3 lock_rest;
uniform float strand_roughness = 0.84;
uniform vec2 swing;
uniform float pivot;
uniform float reach;
uniform bool tied;
uniform mat4 to_chest = mat4(1.0);
uniform mat4 to_head = mat4(1.0);
uniform float collar;
uniform float extension;

void vertex(){
	vec3 root=VERTEX;
	lock_rest=root;
	if(rigid_cut){VERTEX=root;}else if(swept){
		// Short nape follows the skull without the long-hair collar projection.
		float end=smoothstep(.045,.115,-root.y);
		VERTEX.x*=1.-.12*end;
		VERTEX.z-=.009*end;
	}else{
	float rear=1.0-smoothstep(-0.105,-0.020,VERTEX.z);
	if(tied){
		// Rotate the woven length together to preserve the cross section.
		float weight=smoothstep(0.02,0.10,-VERTEX.y);
		float trailing=clamp(swing.x*1.25+0.09,0.0,0.79)*weight;
		vec2 strand=VERTEX.yz-vec2(-0.015,pivot);
		float c=cos(trailing);
		float s=sin(trailing);
		VERTEX.yz=vec2(-0.015,pivot)+mat2(vec2(c,s),vec2(-s,c))*strand;
		VERTEX.x+=swing.y*weight*max(0.0,-strand.x);
		NORMAL.yz=mat2(vec2(c,s),vec2(-s,c))*NORMAL.yz;
	}else{
	float drop=max(0.0,pivot-VERTEX.y+rear*0.018);
	float free_end=smoothstep(0.0,reach,drop);
	float front=smoothstep(-0.04,0.06,VERTEX.z);
	// Keep the hair on either side of the face clear of the neck.
	float wrap=1.0-smoothstep(0.035,0.10,abs(VERTEX.x));
	float flow=mix(1.0,0.64,front);
	float angle=swing.x*flow*smoothstep(0.0,0.048,drop);
	float sway=swing.y*free_end;
	sway+=sign(VERTEX.x)*front*wrap*0.20*abs(angle);
	vec2 offset=vec2(sway,-angle)*drop;
	float shoulder=smoothstep(0.07,0.14,drop);
	// Curl the tips over high collars instead of dragging them through the back.
	VERTEX.y+=rear*shoulder*(-0.018+max(angle,0.0)*0.028);
	VERTEX.x+=sign(VERTEX.x)*smoothstep(0.04,0.09,abs(VERTEX.x))*shoulder*(1.0-rear)*0.021;
	VERTEX.xz+=offset;
	VERTEX.y+=drop*(1.0-sqrt(max(0.1,1.0-dot(vec2(sway,angle),vec2(sway,angle)))));
	NORMAL=normalize(vec3(NORMAL.x,NORMAL.y+NORMAL.x*sway-NORMAL.z*angle,NORMAL.z));
	}
	// Guide long ends over the animated upper back, in torso bind space.
	float ends=smoothstep(0.035,0.108,-root.y);
	vec3 p=(to_chest*vec4(VERTEX,1.0)).xyz;
	float back=1.0-smoothstep(-0.055,0.025,root.z);
	if(sylvan)back=1.-smoothstep(-.038,.032,root.z);
	float low=smoothstep(0.10,0.23,-root.y);
	p.y-=extension*low*(tied?1.0:(0.54+0.46*back));
	float contact=ends*(1.0-smoothstep(1.566,1.638,p.y));
	if(sylvan)contact=ends*(1.-smoothstep(1.55,1.65,p.y));
	float side=smoothstep(0.050,0.11,abs(root.x));
	float width=abs(p.x);
	float depth=collar-0.039*smoothstep(0.012,0.153,width)-0.022*smoothstep(1.49,1.585,p.y);
	float breeze=max(0.0,swing.x)*0.052;
	float surface=depth+breeze+0.55*max(0.0,-root.z-0.076)+0.004*sin(74.0*root.x);
	float rear_end=tied?1.0:back;
	p.z-=contact*rear_end*(max(0.0,p.z+surface)+0.65*min(0.0,p.z+surface+0.014));
	if(!tied){
		float bust=1.0-smoothstep(1.48,1.57,p.y);
		float rim=0.115+0.060*bust;
		p.z+=contact*(1.0-back)*max(0.0,rim-p.z);
		float across=1.0-smoothstep(0.070,depth+0.017,abs(p.z));
		float top=1.535+0.49*(collar-0.139)-0.021*side;
		p.y+=across*ends*max(0.0,top-p.y);
		p.z-=back*low*max(0.0,swing.x)*0.055;
		p.x+=sign(root.x)*side*contact*(0.017+0.021*(1.0-abs(2.0*back-1.0)));
	}
	VERTEX=(to_head*vec4(p,1.0)).xyz;
	if(sylvan && length(cape_down)>.5){
		float h=-root.y;
		// Carry each lock over the shoulder on a smooth curve, then
		// continue along the cloth tangent without a second hinge.
		float t=smoothstep(.005,.205,h);
		float phase=h*48.+root.x*23.;
		vec3 normal=normalize(cross(cape_axis,cape_down));
		float fall=h-.117+.010*sin(root.x*55.);
		vec3 target=cape_pin+cape_down*fall+cape_axis*(root.x+.038*swing.y);
		float wave=.011*sin(phase)+.006*sin(2.*phase+.8);
		target+=normal*(.026-.24*root.z+wave+.012*swing.x);
		vec3 rear_hair=mix(root,target,t);
		rear_hair+=normal*(.028*sin(3.14159*t));
		float curl=smoothstep(.01,.235,h);
		vec3 front_hair=root+curl*vec3(.04*swing.y,-.051,.085+.007*cos(phase));
		front_hair.x-=sign(root.x)*.016*curl;
		front_hair.z+=.004*sin(curl*3.14159);
		VERTEX=mix(rear_hair,front_hair,UV.x);
	}
	}
}
void fragment(){
	ALBEDO=tint.rgb;
	ROUGHNESS=strand_roughness;
	{
		// Follow the lock in bind space so highlights travel with the hair.
		float y=lock_rest.y;
		float u=abs(lock_rest.x)+.32*lock_rest.z-.010*sin(-54.*y+16.*lock_rest.z+.6);
		if(swept)u=abs(lock_rest.x)+.12*lock_rest.z+.009*sin(y*32.+lock_rest.z*12.);
		float phase=u*360.+.8*sin(43.*y);
		float fine=1.-smoothstep(.6,3.,fwidth(phase)*4.);
		float fade=1.-smoothstep(.7,3.,fwidth(phase));
		float fiber=fade*.115*sin(phase)+fine*(.10*sin(phase*3.7)+.07*cos(phase*6.1));
		float gloss=pow(.5+.5*cos(48.*y+phase*.12),4.)*(.25+.75*fade);
		float light=.71+.36*smoothstep(-.13,.095,y)+fiber;
		ALBEDO=tint.rgb*mix(vec3(.72,.49,.34),vec3(1.12,1.05,.94),smoothstep(.45,1.24,light))*light;
		ALBEDO+=tint.rgb*vec3(.32,.47,.60)*gloss;
		ROUGHNESS=swept ? .64-.08*gloss : .59-.15*gloss;
	}
	if(strand_roughness<.6){
		float rim=1.-abs(dot(NORMAL,VIEW));
		ALBEDO+=vec3(.026,.023,.019)*rim*rim;
		SPECULAR=.36;
	}
}
"""

func reset_lock_motion():
	prev_head=null
	head_velocity=Vector3.ZERO
	hair_swing=Vector2.ZERO
	hair_rate=Vector2.ZERO
	hair_drag=0.0

func gait_drag():
	if not player.is_playing():return 0.0
	var gait=String(player.assigned_animation).trim_prefix("Long/").trim_prefix("Male")
	return minf(.52,{"Walk":.045,"Jog":.22,"Run":.42}.get(gait,0.0)*pow(absf(player.get_playing_speed()),2))

func update_locks(delta,sk,rig_space):
	if not loose_motion or not locks.visible:
		if prev_head!=null:reset_lock_motion()
		return
	var local=actor.global_transform.affine_inverse()*socket.global_transform
	if cut in [16,19,20]:local=rig_space*sk.get_bone_global_pose(sk.find_bone("Head"))*socket.transform
	var inv=local.basis.orthonormalized().transposed()
	var dt=minf(delta,.05)
	var velocity=Vector3.ZERO if prev_head==null else inv*(local.origin-prev_head)/dt
	prev_head=local.origin
	head_velocity=head_velocity.lerp(velocity.limit_length(2.2),1.-exp(-16.*dt))
	hair_drag=lerpf(hair_drag,gait_drag(),1.-exp(-8.*dt))
	var down=inv*Vector3.DOWN
	# Limit forward travel at the back of the neck. The braid over the chest
	# has more space to fall forward than these rear-facing lengths.
	var pitch=hair_drag*1.54+head_velocity.z*.10-clampf(down.z,-.23,.19)
	var target=Vector2(clampf(pitch,-.055,.69),clampf(down.x*.45-head_velocity.x*.18,-.23,.23))
	var sylvan_waves=body_select.selected==0 and cut==16
	if sylvan_waves:target*=Vector2(.78,.82)
	var steps=ceili(dt*120)
	var h=dt/steps
	for i in steps:
		hair_rate+=((target-hair_swing)*(185. if hair_tied else 255.)-hair_rate*(17. if hair_tied else (28. if sylvan_waves else 22.)))*h
		hair_swing+=hair_rate*h
	var spine=sk.find_bone("Spine_03")
	var chest=rig_space*sk.get_bone_global_pose(spine)
	var rest=rig_space*sk.get_bone_global_rest(spine)
	var relative=rest*chest.affine_inverse()*local
	var depth=.139 if gear.get("Torso") in ["FieldBlouse","Blouse","BaseTorso","BasicTunic"] else .164
	if gear.get("Cape","") or gear.get("Tabard",""):depth+=.018
	if sylvan_waves and gear.get("Cape")=="SylvanCloak":depth+=.018
	var length_extra=.073 if hair_tied else 0.
	var axis=Vector3.ZERO
	var along=Vector3.ZERO
	var pin=Vector3.ZERO
	if sylvan_waves and parts.SylvanCloak.visible and pose.selected!=5:
		var samples=parts.SylvanCloak.hair_contact
		if samples.size()==20:
			var tr=local.affine_inverse()
			pin=tr*samples[2]
			along=(tr.basis*(samples[17]-samples[2])).normalized()
			axis=(tr.basis*(samples[4]-samples[0])).normalized()
	for mat in hair_colors:
		if sylvan_waves:
			mat.set_shader_parameter("cape_pin",pin)
			mat.set_shader_parameter("cape_axis",axis)
			mat.set_shader_parameter("cape_down",along)
		mat.set_shader_parameter("to_chest",relative)
		mat.set_shader_parameter("to_head",relative.affine_inverse())
		mat.set_shader_parameter("collar",depth)
		mat.set_shader_parameter("extension",length_extra)
		mat.set_shader_parameter("swing",hair_swing)







var swing=Vector2.ZERO
var speed_braid=Vector2.ZERO
var previous_chest
var braid_velocity=Vector3.ZERO
var air_drag=0.0
func update_braid(sk,local,delta):
	var braid=parts.FieldSideBraid
	if not braid.visible:
		previous_chest=null
		braid_velocity=Vector3.ZERO
		air_drag=0.0
		swing=Vector2.ZERO
		speed_braid=Vector2.ZERO
		return
	var bone=sk.find_bone("Spine_03")
	var chest=local*sk.get_bone_global_pose(bone)
	var rest=local*sk.get_bone_global_rest(bone)
	var down=(chest.basis*rest.basis.inverse()).orthonormalized().transposed()*Vector3.DOWN
	var dt=minf(delta,.05)
	var velocity=Vector3.ZERO if previous_chest==null else (chest.origin-previous_chest)/dt
	previous_chest=chest.origin
	# Filter footfalls in chest space.
	var motion=(chest.basis*rest.basis.inverse()).orthonormalized().transposed()*velocity
	braid_velocity=braid_velocity.lerp(motion.limit_length(2.2),1.0-exp(-16.0*dt))
	# The creator runs in place. Estimate forward air speed from the playing gait.
	air_drag=lerpf(air_drag,gait_drag(),1.0-exp(-8.0*dt))
	var pitch=atan2(down.z,-down.y)-air_drag-braid_velocity.z*.065
	var lateral=down.x*.5-braid_velocity.x*.13+air_drag*.24
	var target=Vector2(clampf(pitch,0,.94),clampf(lateral,-.24,.24))
	var steps=ceili(dt*120)
	var h=dt/steps
	for i in steps:
		speed_braid+=((target-swing)*255.-speed_braid*24.)*h
		swing+=speed_braid*h
	var lean=clampf((swing.x-.46)/.48,0,1)
	var values=[clampf(swing.x/.46,0,1)-lean,lean,clampf(-swing.y/.24,0,1),clampf(swing.y/.24,0,1)]
	for i in 4:braid.set_blend_shape_value(i,values[i])

# Front and rear panels follow the thigh immediately on contact, then settle
# independently under a damped restoring force when the thigh moves away.
var hem_motion = {}
func settle_hem(key:String, contact:float, delta:float)->float:
	var motion:Vector2=hem_motion.get(key,Vector2(contact,0.0))
	var dt=minf(delta,.05)
	var steps=maxi(1,ceili(dt*120.0))
	var h=dt/steps
	for i in steps:
		motion.y+=(-625.0*motion.x-34.0*motion.y)*h
		motion.x+=motion.y*h
		if motion.x<=contact:
			motion=Vector2(contact,0.0)
			break
	hem_motion[key]=motion
	return motion.x

func update_briar(sk,local,delta):
	var skirt=parts.BriarSkirt
	for side in ["_L","_R"]:
		var key="Briar"+side
		if not skirt.visible:
			hem_motion.erase(key)
			continue
		var leg=sk.get_bone_global_pose(sk.find_bone("UpperLeg"+side)).origin
		var knee=sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
		var forward=(local.basis*(knee-leg)).normalized().z
		var lift=smoothstep(.08,.91,forward)
		skirt.set_blend_shape_value(skirt.find_blend_shape_by_name("Gather"+side),settle_hem(key,lift,delta))

var drape_state = {}
func update_toe_roll(sk,local):
	if not parts.Feet.visible or parts.Feet.mesh.get_blend_shape_count()!=2:return
	for side in ["_L","_R"]:
		var left=side=="_L"
		var amount=0.0
		if pose.selected in [2,3,4]:
			var ankle=sk.find_bone("Ankle"+side)
			var foot=local*sk.get_bone_global_pose(ankle)*sk.get_bone_global_rest(ankle).affine_inverse()*local.affine_inverse()
			var tip=foot*Vector3(.114 if left else -.114,.002,.178 if body_select.selected==1 else .16)
			var lift=-foot.basis.z.normalized().y
			if body_select.selected==1:
				var contact=1.-smoothstep(-.014,.048,tip.y)
				amount=.62*smoothstep(.02,.77,lift)*contact*(1.-smoothstep(-.04,.19,tip.z))
			else:
				amount=.68*smoothstep(.02,.73,lift)*(1.-smoothstep(.018,.15,tip.y))*(1.-smoothstep(-.09,.13,tip.z))
		parts.Feet.set_blend_shape_value(0 if left else 1,amount)

func _process(delta):
	if zones_dirty:apply_zones()
	if combat_preview.panel:combat_preview.sync(self)
	if mail.panel_motion.is_valid():mail.panel_motion.call()
	if outline_button.button_pressed:sync_outline()
	if not parts.has("Gathered") or delta<=0:return
	var sk=parts.Gathered.get_parent()
	var local=actor.global_transform.affine_inverse()*sk.global_transform
	# Preserve knee volume without changing any animation transforms.
	if parts.BaseLegs.visible or parts.ScaleGuardLeggings.visible or outline_button.button_pressed:
		for side in ["_L","_R"]:
			var knee=sk.get_bone_global_pose(sk.find_bone("LowerLeg"+side)).origin
			var thigh=knee-sk.get_bone_global_pose(sk.find_bone("UpperLeg"+side)).origin
			var shin=sk.get_bone_global_pose(sk.find_bone("Ankle"+side)).origin-knee
			var bend=thigh.angle_to(shin)
			for legs in [parts.BaseLegs,parts.ScaleGuardLeggings]:
				if (legs.visible or (legs==parts.BaseLegs and outline_button.button_pressed)) and legs.mesh.get_blend_shape_count()==2:
					legs.set_blend_shape_value(0 if side=="_L" else 1,smoothstep(.32,2.06,bend))
	if body_select.selected==1 and (parts.BaseTorso.visible or outline_button.button_pressed) and parts.BaseTorso.mesh.get_blend_shape_count()==2:
		for side in ["_L","_R"]:
			var elbow=sk.get_bone_global_pose(sk.find_bone("Elbow"+side)).origin
			var upper=elbow-sk.get_bone_global_pose(sk.find_bone("Shoulder"+side)).origin
			var forearm=sk.get_bone_global_pose(sk.find_bone("Hand"+side)).origin-elbow
			parts.BaseTorso.set_blend_shape_value(0 if side=="_L" else 1,smoothstep(.38,1.98,upper.angle_to(forearm)))
	if body_select.selected==1 and parts.Hands.visible and parts.Hands.mesh.get_blend_shape_count()==1:
		var free_hands=gear.get("Sword","")=="" and gear.get("Shield","")==""
		var relax=float({1:1.0,2:.82,3:.48,4:.34}.get(pose.selected,0.0)) if free_hands else 0.0
		parts.Hands.set_blend_shape_value(0,relax)
	update_toe_roll(sk,local)
	update_briar(sk,local,delta)
	update_braid(sk,local,delta)
	travel_cloak.visible=gear.get("Cape","")=="Mantle"
	wardrobe_cycles.update(self,delta)
	wizard_motion.update(self,delta)
	if travel_cloak.visible:
		parts.Mantle.visible=false
		travel_cloak.wool.albedo_color=parts.Mantle.get_active_material(0).albedo_color
		if not wardrobe_cycles.active.has(travel_cloak):travel_cloak.update(self,delta,long_cloth.skirt if long_cloth.cloth.visible else PackedVector3Array())
	elif travel_cloak.last!=Vector3.ZERO:
		travel_cloak.update(self,delta,PackedVector3Array())
	if parts.SylvanCloak.visible or parts.SylvanCloak.replaying or parts.SylvanCloak.last!=Vector3.ZERO:
		parts.SylvanCloak.update(self,delta,long_cloth.skirt if long_cloth.cloth.visible else PackedVector3Array())
	update_locks(delta,sk,local)
	if parts.SylvanTunic.visible:
		var trailing=Vector3.ZERO
		for i in 3:
			var key=["Elbow_L","Elbow_R","Hips"][i]
			var z=(local*sk.get_bone_global_pose(sk.find_bone(key)).origin).z
			var state=drape_state.get(key,Vector3(z,0,0))
			var dt=clampf(delta,.001,.05)
			var mass=weight_slider.value
			var target=-clampf((z-state.x)/dt,-1.,1.)*(.040 if i<2 else .045)/sqrt(mass)
			state.x=z
			var rate=18./sqrt(mass)
			var steps=ceili(dt*120.)
			for sub in steps:
				state.z+=((target-state.y)*rate*rate-(1.25+.25*mass)*rate*state.z)*dt/steps
				state.y+=state.z*dt/steps
			drape_state[key]=state
			trailing[i]=state.y
		sylvan_wool.set_shader_parameter("lag_z",trailing)
	if not wardrobe_cycles.active.has(parts.ArcaneMantle):parts.ArcaneMantle.update(self,delta,long_cloth.skirt if long_cloth.cloth.visible else PackedVector3Array())
	for slot in ["Gathered","Blouse","FieldBlouse","FieldGathered","BasicTunic","BasicTunicHem"]:
		var garment=parts["BasicTunic" if slot=="BasicTunicHem" else slot]
		for side in ["_L","_R"]:
			var key=slot+side
			if not garment.visible:
				drape_state.erase(key)
				if slot=="BasicTunicHem":
					hem_motion.erase("front"+side)
					hem_motion.erase("rear"+side)
				continue
			var leg=slot.ends_with("Gathered") or slot=="BasicTunicHem"
			var joint=sk.find_bone(("LowerLeg" if slot=="BasicTunicHem" else ("Ankle" if leg else "Elbow"))+side)
			var base=sk.find_bone(("UpperLeg" if leg else "Shoulder")+side)
			var z=(local.basis*(sk.get_bone_global_pose(joint).origin-sk.get_bone_global_pose(base).origin)).z
			if slot=="BasicTunicHem":
				var trailing=settle_hem("rear"+side,smoothstep(.015,.24,-z),delta)
				garment.set_blend_shape_value(garment.find_blend_shape_by_name("Leading"+side),settle_hem("front"+side,smoothstep(.125,.30,z),delta))
				garment.set_blend_shape_value(garment.find_blend_shape_by_name("Trailing"+side),trailing)
			if slot=="BasicTunic":
				var bend=sk.get_bone_rest(joint).basis.get_rotation_quaternion().angle_to(sk.get_bone_pose_rotation(joint))
				garment.set_blend_shape_value(garment.find_blend_shape_by_name("Flex"+side),smoothstep(.18,1.55,bend))
			var state=drape_state.get(key,Vector3(z,0,0))
			var dt=minf(delta,.05)
			var target=clampf((z-state.x)/dt*(.45 if leg else .85),-1,1)
			state.x=z
			var steps=ceili(dt*120)
			var h=dt/steps
			for i in steps:
				state.z+=((target-state.y)*230.0-20.0*state.z)*h
				state.y+=state.z*h
			drape_state[key]=state
			garment.set_blend_shape_value(garment.find_blend_shape_by_name(("HemBack" if slot=="BasicTunicHem" else "Back")+side),clampf(state.y,0,1))
			garment.set_blend_shape_value(garment.find_blend_shape_by_name(("HemAhead" if slot=="BasicTunicHem" else "Ahead")+side),clampf(-state.y,0,1))

var sex_buttons=[]
# The atlas contains bald heads followed by isolated hair meshes. The cell
# order is independent of saved mesh IDs and never changes the active dye.
const STRIP_SIZE=4
var face_buttons={}
var cut_buttons={}
var strips=[]

const BEARDS={0:"Clean-shaven",1:"Wizard",2:"Chiseled"}
var beard_style=0
var beard_panel
var beard_label
var facial_hair
var portrait_cards
var head_cards

func select_beard(id):
	beard_style=id
	sync_head()

# A saved ID is local to one body and one strip. Atlas tiles stay stable
# even when display order changes or the same ID occurs on both bodies.
func make_strip(panel,kind):
	var row=add(panel,HBoxContainer.new())
	var strip={"buttons":{},"by_body":[{},{}],"start":0,"ids":[],"selected":null}
	strips.append(strip)
	var prev=action(row,"\u2039",scroll_strip.bind(strip,-1))
	var cards=add(row,HBoxContainer.new(),true)
	var next=action(row,"\u203a",scroll_strip.bind(strip,1))
	for arrow in [prev,next]:
		arrow.custom_minimum_size.x=36
		arrow.add_theme_font_size_override("font_size",26)
		arrow.tooltip_text=("Previous " if arrow==prev else "Next ")+["heads","hairstyles","beards"][kind]
	for sex in 2:
		var labels=[FEMALE_HEADS,FEMALE_CUTS,{}][kind]
		if sex:labels=[MALE_HEADS,MALE_CUTS,BEARDS][kind]
		var ids=labels.keys()
		strip.ids.append(ids)
		for id in ids:
			var callback=[pick_face,select_cut,select_beard][kind]
			var b=choice_button(cards,"",callback.bind(id))
			strip.by_body[sex][id]=b
			b.hide()
			b.tooltip_text=labels[id]
			b.custom_minimum_size.y=82
			b.expand_icon=true
			b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
			var icon=AtlasTexture.new()
			var tile=-1
			var extra=-1
			if kind==0:
				tile={3:5,4:6}[id] if sex else {6:0,4:1,5:2,7:3,8:4}[id]
			elif kind==1:
				if sex:
					if id==15:extra=3
					else:tile=26
				elif id==22:extra=1
				else:tile={20:7,18:8,19:9,21:10}[id]
			else:extra=[2,5,4][id]
			icon.atlas=head_cards if kind==0 else (portrait_cards if extra>=0 else atlas)
			icon.region=Rect2(extra*128,0,128,128) if extra>=0 else Rect2((tile%7)*128,floori(tile/7.0)*128,128,128)
			icon.filter_clip=true
			b.icon=icon

func scroll_strip(strip,step):
	var ids=strip.ids[body_select.selected]
	strip.start=wrapi(strip.start+step,0,ids.size())
	for b in strip.buttons.values():b.hide()
	for slot in mini(STRIP_SIZE,ids.size()):
		var b=strip.buttons[ids[(strip.start+slot)%ids.size()]]
		b.get_parent().move_child(b,slot)
		b.show()

func sync_strip(strip,sex,id):
	var ids=strip.ids[sex]
	if displayed_sex!=sex:
		for b in strip.buttons.values():b.hide()
		strip.buttons=strip.by_body[sex]
		strip.start=0
	if displayed_sex!=sex or strip.selected!=id:
		strip.selected=id
		var index=ids.find(id)
		if index>=0 and wrapi(index-strip.start,0,ids.size())>=STRIP_SIZE:
			strip.start=index-STRIP_SIZE+1
		scroll_strip(strip,0)
	for key in strip.buttons:
		strip.buttons[key].set_pressed_no_signal(key==id and ids.has(key))

var displayed_sex=-1

func choice_button(row,label,callback):
	var b=action(row,label,callback)
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.custom_minimum_size.y=38
	b.toggle_mode=true
	b.add_theme_stylebox_override("pressed",box("273d4d","e3be80",2))
	return b

func set_female_head(i):
	imported_face=i if i in [6,7,8] else -1
	vale=false
	elf_face=false
	guard_face=false
	honey_face=i==4
	liv_face=i==5

func pick_face(i):
	modern=true
	if body_select.selected==1:
		male_face=i if MALE_HEADS.has(i) else DEFAULT_MALE_HEAD
	else:
		set_female_head(i if FEMALE_HEADS.has(i) else DEFAULT_FEMALE_HEAD)
	sync_head()

var fitted_head

# Bind the portrait to the same skeleton as the torso. Preserve rigid facial
# motion and fade through the neck to the chest below the neckline.
# Match the overlapping palm cuff to the forearm in bind space.
# Use the matching leg mesh in bind space. Bridge the centre instead of
# pulling the front panel into the gap between the thighs.
# Fit in bind space, after measuring BaseTorso and BaseLegs in the creator.
# Rows are height, half-width scale, front scale and rear scale. Keep a
# vertical fall below the hip contact ring (.863).
const SYLVAN_WOMEN = [
	Vector4(.724,.933,.814,.902), Vector4(.804,.954,.815,.903),
	Vector4(.862,.958,.828,.905), Vector4(.900,.963,.868,.914),
	Vector4(.928,.967,.915,.953), Vector4(.97,.976,.938,.995),
	Vector4(1.054,1.,.965,1.), Vector4(1.11,.954,.944,.904),
	Vector4(1.19,.925,.943,.93), Vector4(1.255,.94,.898,.915),
	Vector4(1.32,.942,.937,.929), Vector4(1.38,.934,.916,.949),
	Vector4(1.43,.961,.83,.981), Vector4(1.49,.99,.848,.969),
	Vector4(1.54,1.,1.,1.)]
func sylvan_cut(p:Vector3)->Vector3:
	var rows=SYLVAN_WOMEN
	var scale:Vector4=rows[0]
	for k in range(1,rows.size()):
		var next:Vector4=rows[k]
		if p.y<=next.x:
			scale=scale.lerp(next,clampf(inverse_lerp(scale.x,next.x,p.y),0.,1.))
			break
		scale=next
	p.x*=scale.y
	p.z*=lerpf(scale.w,scale.z,smoothstep(-.025,.025,p.z))
	return p

# Move the hidden end of the neck insert inside the shoulders, leaving
# the visible V and the edge shared with the head alone.
func sylvan_shoulder(p:Vector3)->Vector3:
	var tuck=smoothstep(.060,.097,absf(p.x))*smoothstep(1.467,1.505,p.y)
	p.y-=.018*tuck
	p.z=lerpf(p.z,-.016,.15*tuck)
	return p

# Match the upper-leg influence across the seat to the BaseLegs rings.
# The hip contact row is at .863 m. Keep the centre seam on the pelvis.
func sylvan_skirt(p:Vector3,i:int,bones,weights,binds)->Vector3:
	var x=absf(p.x)
	var side="UpperLeg_L" if p.x>0 else "UpperLeg_R"
	var leg=clampf(1.-(p.y-.860)*5.27,0.,1.)
	var across=clampf(x/lerpf(.063,.080,smoothstep(.799,.863,p.y)),0.,1.)
	var follow=leg*across
	if p.y<.8:follow=maxf(follow,.97*smoothstep(0.,.068,x))
	for k in 4:
		var j=4*i+k
		if bones[j]==binds[side] and weights[j]>0.:
			for n in 4:
				var h=4*i+n
				if bones[h]==binds["Hips"] and weights[h]>0.:
					var transfer=clampf(follow-weights[j],0.,weights[h])
					weights[h]-=transfer
					weights[j]+=transfer
					break
			break
	# Bridge the inner thigh rings so a raised knee cannot leave a
	# single, pelvis-pinned point sticking down between moving panels.
	if p.y<.86 and x<.068:
		var t=smoothstep(-.068,.068,p.x)
		var lift=(1.-smoothstep(.76,.86,p.y))*(1.-smoothstep(.0,.068,x))
		var carry=lerpf(follow,.94,lift)
		bones[i*4]=binds["Hips"]
		bones[i*4+1]=binds["UpperLeg_L"]
		bones[i*4+2]=binds["UpperLeg_R"]
		weights[i*4]=1.-carry
		weights[i*4+1]=carry*t
		weights[i*4+2]=carry*(1.-t)
		weights[i*4+3]=0.
	var waist=smoothstep(.924,.986,p.y)*(1.-smoothstep(1.055,1.073,p.y))
	var outer=smoothstep(.082,.154,x)
	var thigh=(1.-smoothstep(.82,.92,p.y))*smoothstep(.097,.15,x)
	p.x+=.003*signf(p.x)*thigh
	p.z+=.008*thigh*smoothstep(.005,.063,p.z)
	# Clearance at the inside thigh where the front panel bridges both legs.
	var rise=smoothstep(.75,.81,p.y)*(1.-smoothstep(.91,.98,p.y))
	p.z+=.006*rise*smoothstep(.04,.10,p.z)*(1.-smoothstep(.07,.125,x))
	p.x+=signf(p.x)*.007*waist*outer
	p.z+=.009*waist*signf(p.z)*smoothstep(.02,.09,absf(p.z))
	return p

# Ease the side seam off the .196 m widest half-hip. Carry just
# enough width below the contact point for the upper thigh to swing.
func sylvan_hip(p:Vector3,u:float)->Vector3:
	var side=sin(u*TAU)
	var y=p.y
	var radius=.205+.005*(1.-smoothstep(.724,.862,y))
	radius-=.017*smoothstep(.862,.984,y)+.024*smoothstep(.96,1.06,y)
	var weight=smoothstep(.55,.93,absf(side))*(1.-smoothstep(.97,1.054,y))
	var line=signf(side)*pow(absf(side),.84)*radius
	p.x=lerpf(p.x,line,weight)
	return p

func thigh_profile(legs):
	var profile=[]
	for row in 9:profile.append(Vector2.ZERO)
	for surface in legs.mesh.get_surface_count():
		for pt in legs.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if pt.y<.68 or pt.y>1.:continue
			for row in 9:
				var dy=absf(pt.y-(.724+row*.03))
				var sample=Vector2(absf(pt.x),pt.z)-Vector2.ONE*dy*.32
				profile[row]=profile[row].max(sample)
	return profile

func fit_wrist(item,forearm=false,legs=null):
	var profile=thigh_profile(legs) if legs else []
	var male=legs!=null and legs==variants[1].BaseLegs
	var sk=item.get_parent()
	var binds={}
	for i in item.skin.get_bind_count():
		var bone=item.skin.get_bind_name(i)
		if not bone:bone=sk.get_bone_name(item.skin.get_bind_bone(i))
		binds[String(bone)]=i
	var output=ArrayMesh.new()
	output.blend_shape_mode=item.mesh.blend_shape_mode
	for i in item.mesh.get_blend_shape_count():
		output.add_blend_shape(item.mesh.get_blend_shape_name(i))
	var overrides=[]
	for surface in item.mesh.get_surface_count():
		overrides.append(item.get_surface_override_material(surface))
		var a=item.mesh.surface_get_arrays(surface)
		var shapes=item.mesh.surface_get_blend_shape_arrays(surface)
		var pts=a[Mesh.ARRAY_VERTEX]
		var normals=a[Mesh.ARRAY_NORMAL]
		var bones=a[Mesh.ARRAY_BONES]
		var weights=a[Mesh.ARRAY_WEIGHTS]
		for i in pts.size():
			var p=pts[i]
			var x=absf(p.x)
			if legs and item.mesh.surface_get_material(surface).resource_name.ends_with("Forest"):
				if p.y<.97:
					var row=clampf((p.y-.724)/.03,0.,7.999)
					var dims=profile[int(row)].lerp(profile[int(row)+1],fmod(row,1.))
					var drop=1.-smoothstep(.804,.97,p.y)
					var front=smoothstep(.035,.105,p.z)
					var target=dims.y+.018
					var thigh=smoothstep(.018,.075,x)*(1.-smoothstep(.125,.19,x))
					pts[i].z=lerpf(p.z,target,front*(1.-smoothstep(.724,.814,p.y))*thigh*.70)
					# Ease across the outer shorts seam above the opening.
					var seam=smoothstep(.737,.80,p.y)*(1.-smoothstep(.862,.946,p.y))
					var outside=smoothstep(.108,.18,x)
					var ease=seam*outside
					pts[i].x+=signf(p.x)*ease*clampf(dims.x+.022-x,.009,.014)
					pts[i].z+=.008*ease*smoothstep(-.012,.052,p.z)
					var key="UpperLeg"+("_L" if p.x>0 else "_R")
					# Let the side carry some back panel forward, preserving the centre seam.
					var carry=drop*smoothstep(.10,.185,x)
					for j in 4:
						var idx=4*i+j
						if bones[idx]==binds[key] and weights[idx]>0.:
							var support=front*smoothstep(.01,.066,x)*(1.-smoothstep(.81,.94,p.y))
							var gain=maxf(0.,maxf(.44*carry,.93*support)-weights[idx])
							for h in 4:
								if bones[4*i+h]==binds["Hips"]:
									var transfer=minf(weights[4*i+h],gain)
									weights[4*i+h]-=transfer
									weights[idx]+=transfer
				elif x>.21 and x<.54:
					# Same elbow blend interval as the original base forearm rings.
					if x>.395:
						var elbow=clampf((x-.470)/.109,0.,1.)
						var suffix="_L" if p.x>0 else "_R"
						bones[4*i]=binds["Shoulder"+suffix]
						bones[4*i+1]=binds["Elbow"+suffix]
						weights[4*i]=1.-elbow
						weights[4*i+1]=elbow
						weights[4*i+2]=0.
						weights[4*i+3]=0.
					var cuff=smoothstep(.21,.36,x)
					pts[i]+=Vector3(0.,p.y-1.435,p.z+.037).normalized()*.005*cuff
			if legs and not male:
				var fabric=item.mesh.surface_get_material(surface).resource_name
				if fabric=="face" and x<.17 and p.y<1.55:
					var neck=1.-smoothstep(1.473,1.53,p.y)
					pts[i].z=lerpf(p.z,sylvan_cut(p).z*.96,neck)
					pts[i]=sylvan_shoulder(pts[i])
				elif (fabric=="Forest" and (a[Mesh.ARRAY_TEX_UV][i].y>=-.5 or a[Mesh.ARRAY_TEX_UV][i].y< -1.406)) or fabric in ["Belt","Brass","Collar"]:
					pts[i]=sylvan_cut(pts[i])
					if fabric=="Forest" and p.y<1.074:
						pts[i]=sylvan_skirt(pts[i],i,bones,weights,binds)
						pts[i]=sylvan_hip(pts[i],a[Mesh.ARRAY_TEX_UV][i].x)
			if forearm:
				if x<.798:continue
			elif x>.797:continue
			var side="_L" if p.x>0 else "_R"
			var t=smoothstep(.754,.796,x)
			var radial=Vector3(0,p.y-1.43096,p.z+.036)
			var center=Vector3(p.x,1.43096,-.039+.003*t)
			pts[i]=center+radial*lerpf(.74,.96,t)
			normals[i]=(radial.normalized()+Vector3(-signf(p.x)*.12,0,0)).normalized()
			var hand=.42*t
			if forearm:
				# Hide the terminal cap inside the palm.
				pts[i]=Vector3(p.x,1.43096,-.036)+radial.normalized()*.026
				hand=.56
			if output.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:
				for shape in shapes:shape[Mesh.ARRAY_VERTEX][i]+=pts[i]-p
			bones[4*i]=binds["Elbow"+side]
			bones[4*i+1]=binds["Hand"+side]
			weights[4*i]=1.-hand
			weights[4*i+1]=hand
			weights[4*i+2]=0.
			weights[4*i+3]=0.
		a[Mesh.ARRAY_VERTEX]=pts
		a[Mesh.ARRAY_NORMAL]=normals
		a[Mesh.ARRAY_BONES]=bones
		a[Mesh.ARRAY_WEIGHTS]=weights
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
		output.surface_set_material(surface,item.mesh.surface_get_material(surface))
	item.mesh=output
	for i in overrides.size():item.set_surface_override_material(i,overrides[i])

# Blend to the matching body's actual shoulder surface in bind space.
# Keep the chin and face normals intact. Called only at head assembly.
func blend_neck(points:PackedVector3Array,normals:PackedVector3Array):
	var torso=parts.BaseTorso
	var mesh=zone_sources.get(torso,[torso.mesh])[0]
	var samples=PackedVector3Array()
	var directions=PackedVector3Array()
	for s in mesh.get_surface_count():
		var a=mesh.surface_get_arrays(s)
		var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			var p=verts[i]
			if p.y<1.465 or absf(p.x)>.14 or absf(p.z)>.135:continue
			samples.append(p)
			directions.append(a[Mesh.ARRAY_NORMAL][i])
	for i in points.size():
		var p=points[i]
		if p.y>=1.587 or p.z>.065:continue
		var total=Vector3.ZERO
		for j in samples.size():
			var ds=p.distance_squared_to(samples[j])
			if ds<.0049:total+=directions[j]*((1.-ds/.0049)/(.00016+ds))
		if total.length_squared()>.001:
			var t=(1.-smoothstep(1.549,1.587,p.y))*(1.-smoothstep(.047,.065,p.z))
			normals[i]=normals[i].lerp(total.normalized(),t).normalized()

func fit_neck(item,sex,is_portrait):
	var sk=parts.Head.get_parent()
	var output=ArrayMesh.new()
	var binding=Skin.new()
	for bone in ["Head","Neck","Spine_03"]:
		var id=sk.find_bone(bone)
		binding.add_bind(id,(actor.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_rest(id)).affine_inverse())
	for surface in item.mesh.get_surface_count():
		var arrays=item.mesh.surface_get_arrays(surface)
		var points=arrays[Mesh.ARRAY_VERTEX]
		var normals=arrays[Mesh.ARRAY_NORMAL]
		var bones=PackedInt32Array()
		var weights=PackedFloat32Array()
		for i in points.size():
			var p=points[i]
			if is_portrait:
				p=PORTRAIT_CENTER+p*.00105
			var neck=1.0-smoothstep(1.548,1.582,p.y)
			# The new portraits have a lower chin than the legacy male head.
			if is_portrait and sex and male_face>0:
				neck*=1.0-smoothstep(.058,.085,p.z)
			if is_portrait and neck>0:
				var bottom=1.0-smoothstep(1.534 if not sex else 1.550,1.582,p.y)
				var angle=atan2(p.x,p.z+.018)
				var radius=.064 if sex else .062
				if sex and male_face>0:bottom*=1.0-smoothstep(.058,.085,p.z)
				p=p.lerp(Vector3(radius*sin(angle),1.493,.061*cos(angle)-.016),bottom)
			if is_portrait and sex and neck>0:
				p.z-=.016*neck*smoothstep(-.008,.034,p.z)
			if not is_portrait and p.y<1.56:
				# Tuck the lowest ring into the shoulders without changing the jaw.
				var tuck=1.0-smoothstep(1.50,1.56,p.y)
				p.x*=1.0-.15*tuck
				p.z=lerpf(p.z,-.016,.17*tuck)
				p.y-=.012*tuck
			if neck>0:
				var slope=1.0-smoothstep(1.49,1.58,p.y)
				var outward=Vector3(p.x,.035*slope,p.z+.016).normalized()
				normals[i]=normals[i].lerp(outward,.88*neck).normalized()
			# Preserve the original neck weights and shoulder seam. The skull
			# receives a uniform scale in all three axes, including the jaw.
			if is_portrait:
				var influence=smoothstep(1.515,1.568,p.y)
				p+=(p-PORTRAIT_CENTER)*((portrait_factor-1.)*influence)
			if is_portrait and current in [12,14,16]:
				var taper=1.-smoothstep(1.52,1.566,p.y)
				p.x*=1.-.11*taper
				p.z=lerpf(p.z,-.016,.12*taper)
			points[i]=p
			if is_portrait:
				var chest=1.0-smoothstep(1.494,1.555,p.y)
				bones.append_array(PackedInt32Array([0,1,2,0]))
				weights.append_array(PackedFloat32Array([1-neck,neck*(1-chest),neck*chest,0]))
		var role=item.mesh.surface_get_material(surface).resource_name.get_slice(".",0)
		if is_portrait and (role=="skin" or role.begins_with("Jaw tone")):
			# Blend normals at coincident corners without welding UV seams.
			var colors=PackedColorArray()
			for p in points:
				var cheek=1.-smoothstep(.006,.042,Vector2(absf(p.x)-.042,p.y-1.69).length())
				var nose=1.-smoothstep(.004,.022,Vector2(p.x,p.y-1.68).length())
				var front=smoothstep(.04,.085,p.z)
				var ear=smoothstep(.071,.091,absf(p.x))*smoothstep(1.60,1.66,p.y)
				var flush=maxf(ear,maxf(cheek,.57*nose)*front)
				colors.append(Color(1.,1.-.065*flush,1.-.052*flush))
			arrays[Mesh.ARRAY_COLOR]=colors
			item.mesh.surface_get_material(surface).vertex_color_use_as_albedo=true
			var sums={}
			for i in points.size():sums[points[i]]=sums.get(points[i],Vector3.ZERO)+normals[i]
			for i in points.size():
				var avg=sums[points[i]].normalized()
				if normals[i].dot(avg)>.55:normals[i]=normals[i].lerp(avg,.72).normalized()
		arrays[Mesh.ARRAY_VERTEX]=points
		if is_portrait:blend_neck(points,normals)
		arrays[Mesh.ARRAY_NORMAL]=normals
		if is_portrait:
			arrays[Mesh.ARRAY_BONES]=bones
			arrays[Mesh.ARRAY_WEIGHTS]=weights
			if current in [12,14]:
				# Normalized bind-space landmarks for dyes across split UV islands.
				var masks=PackedColorArray()
				for p in points:
					masks.append(Color(smoothstep(1.531,1.606,p.y),clampf(absf(p.x)*5.,0.,1.),clampf((p.y-1.708)*5.+.5,0.,1.),smoothstep(.07,.10,p.z)))
				arrays[Mesh.ARRAY_COLOR]=masks
			if current in [7,8,9,10,12,14,16]:
				# Use bind-space height and depth for the scalp and neck fades.
				# VERTEX is already skinned when the material runs.
				var rest_yz=PackedVector2Array()
				for p in points:rest_yz.append(Vector2(p.y,p.z))
				arrays[Mesh.ARRAY_TEX_UV2]=rest_yz
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		output.surface_set_material(surface,item.mesh.surface_get_material(surface))
	item.mesh=output
	if is_portrait:
		item.reparent(sk,false)
		item.transform=Transform3D.IDENTITY
		item.skin=binding
		item.skeleton=NodePath("..")





const ZONE_NAMES=["Shoulders","Chest","Upper arms","Waist","Hips","Thighs","Calves","Build","Frame","Muscularity","Fullness","Leg length","Arm length","Neck","Forearms","Seat","Torso Length","Hip Length","Chest Depth","Pectoral Size","Pectoral Height","Deltoid Depth","Wrist Thickness","Hand Size","Abdomen Depth","Glute Height","Ankle Thickness","Foot Size"]
# Frame, muscle, fullness, leg balance, reach, shoulders, waist, hips
const PROFILES={
	"Slender":[-68,-40,-62,46,10,-22,-27,-16],
	"Wiry":[-29,58,-72,18,34,2,-38,-24],
	"Average":[0,0,0,0,0,0,0,0],
	"Athletic":[22,65,-32,32,12,38,-30,0],
	"Powerful":[68,96,6,0,12,53,4,15],
	"Stocky":[56,43,40,-78,-36,20,42,26],
	"Full":[0,-18,83,0,0,-10,12,56],
	"Heavy":[62,18,100,-31,-8,22,58,37]
}
# Male-only adjustments after converting the shared leg/torso balance.
# Apply only on explicit preset selection so saved edits round-trip intact.
const MALE_PRESET_OVERRIDES={
	"Slender":{"Frame":-54,"Muscularity":-20,"Fullness":-14,"Waist":23,"Hips":-3,"Abdomen Depth":8},
	"Wiry":{"Fullness":-20,"Waist":46,"Hips":-16,"Chest":-36,"Chest Depth":-39,"Abdomen Depth":28},
	"Average":{"Frame":35,"Fullness":77,"Waist":92,"Hips":-20,"Abdomen Depth":80,"Upper arms":-8,"Seat":-15,"Chest Depth":17},
	"Athletic":{"Muscularity":89,"Pectoral Size":60,"Deltoid Depth":62,"Upper arms":18,"Thighs":18,"Waist":93,"Chest Depth":15,"Abdomen Depth":43,"Hips":0,"Chest":-22,"Fullness":-24,"Pectoral Height":20},
	"Powerful":{"Fullness":2,"Pectoral Size":65,"Deltoid Depth":74,"Upper arms":39,"Forearms":28,"Thighs":21,"Neck":28,"Chest Depth":20,"Waist":86,"Abdomen Depth":66,"Hips":10,"Pectoral Height":14},
	"Stocky":{"Frame":80,"Muscularity":61,"Fullness":43,"Shoulders":42,"Neck":44,"Upper arms":22,"Thighs":30,"Calves":18,"Waist":77,"Abdomen Depth":34,"Hips":16,"Pectoral Size":20,"Deltoid Depth":27},
	"Heavy":{"Frame":84,"Waist":100,"Abdomen Depth":94,"Hips":52,"Seat":25,"Fullness":100,"Muscularity":0,"Shoulders":6}
}
var natural
var profile_buttons=[]
var profile_label
const FemaleBody=preload("res://creator/female_body.gd")
var female=FemaleBody.new()
const SmockFit=preload("res://creator/smock_fit.gd")
const MaleBody=preload("res://creator/male_body.gd")
var male=MaleBody.new()
var male_page

func set_profile(index):
	var z=zones[body_select.selected]
	var global_height=z.get("Overall Height",0)
	var inches=z.get("height_in",DEFAULT_INCHES[body_select.selected])
	var linked=z.get("linked",true)
	z.clear()
	z.height_in=inches
	z.linked=linked
	var fields=["Frame","Muscularity","Fullness","Leg length","Arm length","Shoulders","Waist","Hips"]
	var values=PROFILES.values()[index]
	for i in fields.size():z[fields[i]]=values[i]
	if body_select.selected==0:
		zones[0]=FemaleBody.migrate(z)
		zones[0]["Overall Height"]=global_height
	else:
		zones[1]=MaleBody.migrate(z)
		zones[1].male_version=MaleBody.CURRENT_VERSION
		zones[1].merge(MALE_PRESET_OVERRIDES.get(PROFILES.keys()[index],{}),true)
	refresh_zones()
	mark_profile(index)

func mark_profile(index):
	for i in profile_buttons.size():profile_buttons[i].set_pressed_no_signal(i==index)
	profile_label.text="Custom" if index<0 else PROFILES.keys()[index]
	zones[body_select.selected]["preset"]=index

var zones=[{},{}]
var zone_controls={}
var zone_sources={}
var zones_dirty=false

func setup_zones():
	var page=pages.Body
	page.add_theme_constant_override("separation",5)
	var line=add(page,HBoxContainer.new())
	caption(line,"PRESET",true)
	profile_label=caption(line,"Average",true)
	var grid=add(page,GridContainer.new())
	grid.columns=4
	for i in PROFILES.size():
		var button=action(grid,PROFILES.keys()[i],set_profile.bind(i))
		button.toggle_mode=true
		button.size_flags_horizontal=SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",14)
		button.add_theme_stylebox_override("pressed",box("273d4d","e3be80",2))
		profile_buttons.append(button)
	var container=page
	female.setup(self,container)
	male_page=add(container,VBoxContainer.new())
	page=male_page
	natural=add(page,CheckButton.new())
	natural.text="Maintain natural proportions"
	natural.tooltip_text="Blend regional changes into neighboring areas. Frame and body composition always affect the whole body."
	natural.toggled.connect(func(on): zones[body_select.selected]["linked"]=on;zones_dirty=true)
	heading(page,"GENERAL")
	var height_row=add(page,HBoxContainer.new())
	var label_h=caption(height_row,"Overall Height")
	label_h.size_flags_horizontal=SIZE_FILL
	label_h.custom_minimum_size.x=105
	height_slider=add(height_row,HSlider.new(),true)
	height_slider.min_value=54
	height_slider.max_value=78
	height_slider.tooltip_text="Base height before independent leg and torso adjustments"
	height_slider.step=.5
	height_slider.tick_count=5
	height_slider.ticks_on_borders=true
	height_slider.custom_minimum_size.y=34
	height_label=caption(height_row,"",true)
	height_label.size_flags_horizontal=SIZE_FILL
	height_label.custom_minimum_size.x=68
	height_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	height_slider.value_changed.connect(change_height)
	action(height_row,"\u21ba",func():change_height(DEFAULT_INCHES[body_select.selected])).tooltip_text="Reset height"
	male.stature=caption(page,"",true)
	for group in MaleBody.GROUPS:
		heading(page,group)
		for key in MaleBody.GROUPS[group]:
			var row=add(page,HBoxContainer.new())
			var label=caption(row,MaleBody.LABELS.get(key,key))
			label.size_flags_horizontal=SIZE_FILL
			label.custom_minimum_size.x=161
			label.add_theme_font_size_override("font_size",14)
			var slider=add(row,HSlider.new(),true)
			slider.min_value=-100
			slider.max_value=100
			slider.step=1
			slider.tick_count=3
			slider.ticks_on_borders=true
			slider.custom_minimum_size=Vector2(82,31)
			slider.tooltip_text=label.text+"   -100% to 100%"
			if key in ["Leg length","Torso Length"]:slider.tooltip_text="Changes stature independently of Overall Height"
			if key=="Hip Length":slider.tooltip_text="Redistributes length while holding stature constant"
			slider.value_changed.connect(change_zone.bind(key))
			var value=caption(row,"0%",true)
			value.size_flags_horizontal=SIZE_FILL
			value.custom_minimum_size.x=55
			value.add_theme_font_size_override("font_size",14)
			value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			action(row,"↺",change_zone.bind(0,key)).tooltip_text="Reset "+label.text
			zone_controls[key]=[slider,value]
	add(container,HSeparator.new())
	action(container,"Reset body",reset_zones)
	refresh_zones()

func change_height(inches):
	var sex=body_select.selected
	zones[sex]["height_in"]=inches
	apply_stature(sex)

func reset_zones():
	zones[body_select.selected].clear()
	refresh_zones()

func refresh_zones():
	apply_stature(body_select.selected)
	var z=zones[body_select.selected]
	var index=z.get("preset",2 if z.is_empty() and body_select.selected==0 else -1)
	male_page.visible=body_select.selected==1
	female.page.visible=not male_page.visible
	if body_select.selected==0:
		z.morph_version=1
		for key in female.controls:
			z[key]=int(z.get(key,0))
			female.show_value(key,z[key])
		mark_profile(index)
		zones_dirty=true
		return
	z.male_version=z.get("male_version",MaleBody.CURRENT_VERSION)
	natural.set_pressed_no_signal(z.get("linked",true))
	for key in zone_controls:
		change_zone(z.get(key,0),key)
	mark_profile(index)

func change_zone(value,key):
	if body_select.selected==0:
		if not female.controls.has(key):return
		mark_profile(-1)
		var v=clampi(roundi(value),int(female.controls[key][0].min_value),100)
		zones[0][key]=v
		female.show_value(key,v)
		zones_dirty=true
		return
	if not zone_controls.has(key):return
	value=clampi(roundi(value),-100,100)
	mark_profile(-1)
	zones[body_select.selected][key]=int(value)
	zone_controls[key][0].set_value_no_signal(value)
	zone_controls[key][1].text="%+d%%"%int(value) if value else "0%"
	zones_dirty=true

# Work in bind space so every layer gets the same offset at a given point.
# All dimensions in the shared bind space. Each peak fades to zero at its joints.
func peak(a:float,lo:float,mid:float,hi:float)->float:
	return smoothstep(lo,mid,a)*(1.-smoothstep(mid,hi,a))

func definition_for(id):
	match id:
		"Harness","StuddedHarness","RidingLegs","StuddedRidingLegs","HideGloves","Tassets","StuddedTassets","HartCoat","HartGuards","HartLegs","HartGloves","HartBoots":return .41
		"RivetCoat","BrigRidingLegs","BrigRidingBoots","RivetGloves":return .24
		"Gambeson","Tabard":return .49
		"Kestrel","WizardRobe","LinenDress","EverydayLinen","WorkLinen","SylvanTunic","BasicTunic","Blouse","FieldBlouse","FieldTailoring","Gathered","FieldGathered","Legs","Torso":return .74
	return 1.

# Rest-space tailoring. The same offsets follow normalized motion shapes.
# Rear envelope in cm, sampled from the untouched HD Neutral F export.
# Columns are lateral distances 0, 3, 6, 9, 12 and 15 cm. Rows start at 74 cm.
const NEUTRAL_REAR=[
	[3.5,7.3,8.4,8.5,8.2,6.9],[3.7,7.6,9.2,9.4,8.8,7.2],
	[6.4,9.8,11.,11.,10.,7.8],[9.9,12.,12.3,12.2,11.3,8.5],
	[10.9,12.9,13.3,12.8,11.3,9.],[12.,13.4,13.6,13.2,11.8,8.7],
	[12.3,13.5,13.7,13.2,11.8,8.8],[12.2,13.5,13.7,13.1,11.7,8.],
	[12.2,13.3,13.5,12.7,10.8,7.1],[11.9,12.7,13.,12.2,10.2,6.6],
	[10.9,11.8,11.8,11.4,9.8,6.],[10.3,10.4,10.3,9.9,8.4,4.5],
	[9.5,9.4,9.,8.7,7.3,4.2],[8.7,8.8,8.5,7.9,6.1,2.3]]
func neutral_depth(row,col):
	var i=mini(4,int(col))
	return lerpf(NEUTRAL_REAR[row][i],NEUTRAL_REAR[row][i+1],col-i)
const FEMALE_FIT=["BaseLegs","Torso","BasicTunic","Blouse","FieldBlouse","FieldTailoring","LinenDress","WizardRobe","Tabard","RidingLegs","StuddedRidingLegs","BrigRidingLegs","Legs","Gathered","FieldGathered","Gambeson"]
func female_fit(p:Vector3,id:String)->Vector3:
	var x=absf(p.x)
	var h=p.y
	var rear=smoothstep(.015,.106,-p.z)
	if id=="BaseLegs":
		# Match hip span and register the lower fold at the shorts hem.
		var row=clampf((h-.78)*50.,0.,13.)
		var col=minf(5.,x*.88/.03)
		var r=mini(12,int(row))
		var depth=lerpf(neutral_depth(r,col),neutral_depth(r+1,col),row-r)
		var influence=smoothstep(.778,.827,h)*(1.-smoothstep(.974,1.04,h))
		influence*=smoothstep(.045,.116,-p.z)*(1.-smoothstep(.117,.17,x))
		p.z=lerpf(p.z,-.032-.011*depth,.91*influence)
	elif id=="Tabard":
		p.z-=.019*rear*smoothstep(1.24,1.37,h)*(1.-smoothstep(1.46,1.555,h))
	elif id in ["RidingLegs","StuddedRidingLegs","BrigRidingLegs","Legs","Gathered","FieldGathered"]:
		var seat=smoothstep(.804,.914,h)*(1.-smoothstep(.954,1.046,h))
		var curve=exp(-pow((x-.072)/.063,2.))
		var fitted=id.ends_with("RidingLegs")
		p.z-=rear*seat*(curve*(.011 if fitted else .005)-.004*exp(-x*x/.0008))
		if id in ["Gathered","FieldGathered"]:
			p.z+=.018*rear*smoothstep(1.038,1.09,h)
	else:
		var cap=smoothstep(.09,.163,x)*(1.-smoothstep(.19,.27,x))*smoothstep(1.444,1.517,h)
		p.y-=cap*(.013 if id in ["LinenDress","WizardRobe","Torso"] else .006)
		var back=smoothstep(1.165,1.36,h)*(1.-smoothstep(1.426,1.52,h))
		p.z+=rear*back*(.004*exp(-x*x/.0012)-.003*exp(-pow((x-.074)/.049,2.)))
		if id in ["Torso","Gambeson"]:
			var hem=1.-smoothstep(.82,1.114,h)
			p.z+=rear*hem*(.043 if id=="Torso" else .014)
			p.x*=1.-hem*(.085 if id=="Torso" else .03)
	return p

# Shape the neckline in rest space so trim and skin follow the same motion.
const NECKLINE_FIT={"BaseTorso":0.0,"BriarTop":1.0,"Blouse":.86,"FieldBlouse":.84,"FieldTailoring":.84,"BasicTunic":.48,"Torso":.28,"LinenDress":.32,"WizardRobe":.25}
func neckline_fit(data,id,material,bust):
	var points=data[Mesh.ARRAY_VERTEX]
	var skin=material is StandardMaterial3D and (material.resource_name.get_slice(".",0)=="face" or material.resource_name.ends_with(".face"))
	var exposed=skin and id in ["BaseTorso","BriarTop","Blouse","FieldBlouse"]
	var colors=PackedColorArray()
	if exposed:
		material.vertex_color_use_as_albedo=true
		colors.resize(points.size())
		colors.fill(Color.WHITE)
	var strength=clampf(1.+.55*bust,.35,1.4)
	for i in points.size():
		var p=points[i]
		if p.z<.02 or p.y<1.29 or p.y>1.51 or absf(p.x)>.14:continue
		var x=absf(p.x)
		var front=smoothstep(.058,.115,p.z)
		if id=="BaseTorso" and not skin and p.z>.02:
			var strap=smoothstep(1.423,1.448,p.y)*(1.-smoothstep(1.468,1.51,p.y))
			points[i].z+=strap*(.003+.012*absf(bust))
		var shape=front*NECKLINE_FIT[id]*strength
		var h=p.y-1.383
		var bulge=exp(-pow((x-.049)/.044,2.)-pow((h+.012)/.06,2.))
		var valley=exp(-pow(x/.022,2.)-pow((h-.012)/.042,2.))
		points[i].z+=shape*(.009*bulge-.009*valley)
		if exposed:
			var occlusion=front*strength*exp(-pow(x/.011,2.)-pow((h-.008)/.026,2.))
			colors[i]=Color.WHITE.lerp(Color(.52,.34,.28),minf(occlusion,.9))
	data[Mesh.ARRAY_VERTEX]=points
	if exposed:data[Mesh.ARRAY_COLOR]=colors

# Same leatherwork in all cases. Take up the extra allowance for a bare
# base or fine wool, including the buckle positions and the shoulder straps.
func kestrel_cut(p:Vector3,layer:String)->Vector3:
	var direct=layer=="BaseTorso"
	var y=p.y
	var waist=1.-smoothstep(1.19,1.315,y)
	var front=smoothstep(-.04,.04,p.z)
	var edges=smoothstep(1.37,1.47,y)
	var ease=1. if direct else .7
	var width=(.033+.046*waist)*ease
	p.x*=1.-width*(1.-edges)
	var hollow=exp(-pow((y-1.19)/.052,2.))
	var top=smoothstep(1.405,1.49,y)
	var chest=(.035+.08*waist+.06*hollow)*ease
	var back=(.074+.055*waist)*ease
	p.y+=.005*smoothstep(1.46,1.525,y)
	p.z*=1.-lerpf(back,chest,front)*(1.-top)
	# The pointed leather edge overlaps the skirt's fitted waist.
	if layer=="SylvanTunic":
		var rim=1.-smoothstep(1.035,1.103,y)
		p.x*=1.+.057*rim
		p.z*=1.+lerpf(.094,.07,front)*rim
		# Ease the underarm edge around the wool during the forward swing.
		var armhole=smoothstep(.068,.14,absf(p.x))*peak(y,1.236,1.347,1.43)
		p.x*=1.+.042*armhole
		p.z*=1.+.034*armhole
	return p

var linen_bodice=preload("res://creator/linen_bodice.gd").new()

func apply_zones():
	zones_dirty=false
	mail.sync(self)
	var v=PackedFloat32Array()
	var neutral=true
	var is_female=body_select.selected==0
	shoulder_width.adjustments=[]
	if is_female:
		var settings=zones[0]
		for key in female.controls:
			var value=settings.get(key,0)
			v.append(.01*value)
			if value and key!="Overall Height":neutral=false
		female.evaluate(settings)
		female.sync_rig(shoulder_width,settings)
		apply_stature(0)
	else:
		for key in ZONE_NAMES:
			var value=zones[body_select.selected].get(key,0)
			v.append(value*.01)
			if value!=0:neutral=false
		var frame=v[8]
		var muscle=v[9]
		var fat=v[10]
		var linked=zones[body_select.selected].get("linked",true)
		if linked:
			v[14]+=.28*v[2]
			v[13]+=.18*v[0]
			v[6]+=.22*v[5]
			v[5]+=.28*v[4]
			v[15]+=.32*v[4]
			v[1]+=.16*v[0]+.13*v[3]
			v[18]+=.16*v[1]
			v[22]+=.17*v[14]
			v[26]+=.17*v[6]
			v[4]+=.14*v[3]
		v[0]+=.52*frame+.14*muscle
		v[1]+=.38*frame+.42*muscle+.25*fat
		v[2]+=.56*muscle+.42*fat
		v[3]+=.17*frame+.86*fat
		v[4]+=.30*frame+.39*fat
		v[5]+=.36*muscle+.55*fat
		v[6]+=.39*muscle+.22*fat
		v[18]+=.22*frame+.22*muscle+.18*fat
		v[19]+=.35*muscle
		v[7]+=.30*frame+.43*fat+.12*muscle
		v[13]+=.35*frame+.38*muscle+.16*fat
		v[14]+=.25*frame+.56*muscle+.17*fat
		v[15]+=.37*muscle+.46*fat

		# Previous saves stop at the original width limit. New profiles can
		# use the combined waist, frame and fullness range above that limit.
		var waist_limit=2.03 if zones[1].get("male_version",1)>=2 else 1.
		for i in v.size():v[i]=clampf(v[i],-1.,waist_limit if i==3 else 1.)
		male.sync_rig(shoulder_width,v)
		apply_stature(1)
	# The mask reads these meshes even when their clothing slot is occupied.
	var outline_sources=["BaseTorso","BaseLegs"] if outline_button.button_pressed else []
	for slot in ["Armor","Torso","Legs","Belt","Boots","Tassets","Tabard","Pouches","Cape","Gloves","FieldTailoring","FieldSideBraid","PortraitNeck"]+mail.layers.keys()+outline_sources:
		if slot=="Armor" and mail.current:continue
		if is_female and slot=="PortraitNeck":continue
		if slot=="Tassets" and gear.get("Tassets","")=="ScaleTassets":continue
		var id=slot if slot in outline_sources or mail.layers.has(slot) or slot=="PortraitNeck" or slot.begins_with("Field") else gear.get(slot,"")
		if id in ["","ArcaneMantle","SylvanCloak"]:continue
		var item=mail.layers[id] if mail.layers.has(id) else (fitted_head if slot=="PortraitNeck" else parts[id])
		if not item or (not item.visible and slot not in outline_sources):continue
		var definition=definition_for(id)
		var prev=zone_sources.get(item,[])
		var original=item.mesh
		if prev and original==prev[1]:original=prev[0]
		var base_fit=id=="BaseTorso" and body_select.selected==0 and gear.get("Armor","")=="Kestrel"
		var cut_for=gear.Torso if id=="Kestrel" and gear.Torso in ["BaseTorso","SylvanTunic"] else ""
		var tucked_waist=id=="BaseLegs" and body_select.selected==0 and gear.Torso=="SylvanTunic"
		var fit_key="Direct" if base_fit else ("Tucked" if tucked_waist else cut_for)
		var smock=is_female and gear.get("Torso")=="EverydayLinen" and id in ["EverydayLinen","BaseLegs","ScaleGuardLeggings"]
		if smock:fit_key+=":Smock"
		var signature=v if is_female else male.signature(id,v)
		if prev and item.mesh==prev[1] and prev[2]==signature and prev[3]==fit_key:continue
		var tailor=body_select.selected==0 and id in FEMALE_FIT
		var neckline=body_select.selected==0 and NECKLINE_FIT.has(id)
		var study_part=id in (FemaleBody.PARTS if is_female else MaleBody.PARTS)
		if not study_part and neutral and not tailor and not neckline and not cut_for and not smock and item.mesh==original:continue
		var result=original
		if smock or study_part or not neutral or tailor or neckline or cut_for:
			result=ArrayMesh.new()
			for i in original.get_blend_shape_count():result.add_blend_shape(original.get_blend_shape_name(i))
			result.blend_shape_mode=original.blend_shape_mode
			for s in original.get_surface_count():
				if study_part:
					var fitted=female.surface(id,s,original,self,base_fit,tucked_waist) if is_female else male.surface(id,s,original,v)
					var visible_data=SmockFit.visible_faces(fitted[0],id+str(s)) if smock else fitted[0]
					result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,visible_data,fitted[1])
					result.surface_set_material(s,original.surface_get_material(s))
					if not is_female and fitted[0][Mesh.ARRAY_COLOR]!=null:
						var mat=item.get_active_material(s)
						if mat is StandardMaterial3D:mat.vertex_color_use_as_albedo=true
					continue
				var data=original.surface_get_arrays(s)
				if smock and id=="EverydayLinen":
					if s==1:
						var exposed=SmockFit.exposed_skin(self,data)
						result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,exposed)
						result.surface_set_material(s,original.surface_get_material(s))
						continue
					if SmockFit.compatible(data):data[Mesh.ARRAY_VERTEX]=SmockFit.bind.duplicate()
				elif smock:data=SmockFit.visible_faces(data,id+str(s))
				var bind_points=data[Mesh.ARRAY_VERTEX]
				if is_female and id=="LinenDress":bind_points=bind_points.duplicate()
				if base_fit and original.surface_get_material(s).resource_name=="Black jersey":
					base_under_armor(data)
				if neckline:
					var material=item.get_surface_override_material(s)
					if not material:material=original.surface_get_material(s)
					neckline_fit(data,id,material,0.)
				var points=data[Mesh.ARRAY_VERTEX]
				var shapes=original.surface_get_blend_shape_arrays(s)
				for i in points.size():
					var p=points[i]
					if cut_for:p=kestrel_cut(p,cut_for)
					if is_female:
						var fitted_point=female_fit(p,id) if tailor else p
						points[i]=fitted_point if neutral else female.garment(fitted_point)
					else:
						if slot=="PortraitNeck":
							var neck=smoothstep(1.44,1.522,p.y)*(1.-smoothstep(1.546,1.596,p.y))*(1.-smoothstep(.067,.115,absf(p.x)))
							points[i]+=Vector3(p.x*.12,0.,(p.z+.016)*.115)*v[13]*neck
						else:points[i]=male.point(p,v,definition)
					if id=="BaseTorso" and p.y<1.067:
						var tucked=points[i]
						tucked.z-=.013*(1.0-smoothstep(1.02,1.067,p.y))*smoothstep(.04,.09,p.z)
						points[i]=tucked
					if original.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:
						for shape in shapes:shape[Mesh.ARRAY_VERTEX][i]+=points[i]-bind_points[i]
				data[Mesh.ARRAY_VERTEX]=points
				if is_female and id=="LinenDress" and female.chest_changed:
					female.fit_bodice_normals(data,bind_points)
				if is_female and id=="LinenDress" and s==0:
					linen_bodice.fit(female,data,bind_points)
				if smock and id=="EverydayLinen":
					data[Mesh.ARRAY_NORMAL]=preload("res://creator/body_fit.gd").normals(points,data[Mesh.ARRAY_INDEX],false,false)
				# Retain custom float channels (including armor panel coordinates) during refits.
				result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,shapes,{},original.surface_get_format(s))
				result.surface_set_material(s,original.surface_get_material(s))
		var materials=[]
		for s in original.get_surface_count():materials.append(item.get_surface_override_material(s))
		item.mesh=result
		for s in materials.size():item.set_surface_override_material(s,materials[s])
		if slot!="PortraitNeck":
			var panels=mail.layers.has(id) and item.skin and item.skin.get_bind_count()>49
			var body_fit=female if is_female else male
			body_fit.adjust_skin(item,panels)
		zone_sources[item]=[original,result,signature,fit_key]
	mail.finish_fit(self)














































var outline_button
var weight_slider
var outline_view
var mask_view
var mask_camera
var mask_image
var mask_parts=[]
func toggle_outline(on):
	if on:zones_dirty=true
	if not on:
		for copy in mask_parts:copy.queue_free()
		mask_parts.clear()
		mask_image.queue_free()
		mask_view.queue_free()
		return
	mask_view=add(self,SubViewport.new())
	mask_view.world_3d=camera.get_world_3d()
	mask_view.transparent_bg=true
	mask_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	mask_camera=add(mask_view,Camera3D.new())
	mask_camera.cull_mask=1<<18
	mask_image=add(outline_view,TextureRect.new())
	mask_image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mask_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mask_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask_image.texture=mask_view.get_texture()
	var effect=ShaderMaterial.new()
	effect.shader=Shader.new()
	effect.shader.code="""
shader_type canvas_item;
void fragment(){
	vec2 d=TEXTURE_PIXEL_SIZE*1.45;
	float a=texture(TEXTURE,UV).a;
	float delta=max(abs(a-texture(TEXTURE,UV+d.xy).a),abs(a-texture(TEXTURE,UV-d.xy).a));
	delta=max(delta,max(abs(a-texture(TEXTURE,UV+vec2(d.x,-d.y)).a),abs(a-texture(TEXTURE,UV-vec2(d.x,-d.y)).a)));
	COLOR=vec4(.22,.96,1.,delta);
}
"""
	mask_image.material=effect
	var solid=StandardMaterial3D.new()
	solid.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 5:
		var node=MeshInstance3D.new()
		node.layers=1<<18
		node.material_override=solid
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mask_parts.append(node)
	sync_outline()

func sync_outline():
	mask_view.size=camera.get_viewport().size
	mask_camera.global_transform=camera.global_transform
	mask_camera.projection=camera.projection
	mask_camera.fov=camera.fov
	mask_camera.size=camera.size
	var refs=[parts.BaseTorso,parts.BaseLegs,parts.Hands,parts.Feet,fitted_head if is_instance_valid(fitted_head) and fitted_head.visible else parts.Head]
	for i in refs.size():
		var src=refs[i]
		var dst=mask_parts[i]
		if dst.get_parent()!=src.get_parent():
			if dst.get_parent():dst.get_parent().remove_child(dst)
			src.get_parent().add_child(dst)
		if dst.mesh!=src.mesh:dst.mesh=src.mesh
		dst.transform=src.transform
		dst.skin=src.skin
		dst.skeleton=src.skeleton
		for j in src.mesh.get_blend_shape_count():dst.set_blend_shape_value(j,src.get_blend_shape_value(j))
