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
	var amount:=0.0
	var joints=[]
	var pelvis:=0.0
	var reach:=0.0
	var stride:=0.0
	var limbs=[]
	var spine=[]
	var hips:int
	var leg_span:float
	var upper_span:float
	func _process_modification():
		var sk=get_skeleton()
		if not sk:return
		if joints.is_empty():
			for side in ["_L","_R"]:
				var joint=sk.find_bone("Shoulder"+side)
				if joint>=0:
					var rest=sk.get_bone_global_rest(joint).origin
					var parent=sk.get_bone_parent(joint)
					var axis=sk.get_bone_global_rest(parent).basis.inverse()*Vector3.RIGHT
					joints.append([joint,signf(rest.x),parent,axis])
				var thigh=sk.find_bone("UpperLeg"+side)
				var axis_hip=sk.get_bone_global_rest(sk.get_bone_parent(thigh)).basis.inverse()*Vector3.RIGHT
				limbs.append([thigh,axis_hip*signf(sk.get_bone_global_rest(thigh).origin.x),sk.find_bone("LowerLeg"+side),sk.find_bone("Ankle"+side),sk.find_bone("Elbow"+side),sk.find_bone("Hand"+side)])
			hips=sk.find_bone("Hips")
			for bone in ["Spine_01","Spine_02","Spine_03"]:
				spine.append(sk.find_bone(bone))
			leg_span=sk.get_bone_global_rest(limbs[0][3]).origin.z-sk.get_bone_global_rest(limbs[0][0]).origin.z
			upper_span=sk.get_bone_global_rest(hips).origin.z-sk.get_bone_global_rest(spine.back()).origin.z
		# Trade leg length for spine length. Offset the root along the rig's up axis.
		if stride!=0.0:
			var pelvis_pose=sk.get_bone_global_pose(hips)
			pelvis_pose.origin.z-=stride*leg_span
			sk.set_bone_global_pose(hips,pelvis_pose)
			for joint in spine:
				sk.set_bone_pose_position(joint,sk.get_bone_pose_position(joint)*(1.-stride*leg_span/upper_span))
		for chain in limbs:
			sk.set_bone_pose_position(chain[0],sk.get_bone_pose_position(chain[0])+chain[1]*pelvis)
			for j in range(2,6):
				sk.set_bone_pose_position(chain[j],sk.get_bone_pose_position(chain[j])*(1.+(stride if j<4 else reach)))
		for pair in joints:
			var pose=sk.get_bone_global_pose(pair[0])
			var lateral=sk.get_bone_global_pose(pair[2]).basis*pair[3]
			pose.origin+=lateral*(pair[1]*amount)
			sk.set_bone_global_pose(pair[0],pose)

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
		caption(pages[key],key.to_upper(),true)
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
	for key in ["Rowan","Base","Sylvan"]:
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
	beard_button=add(left,CheckBox.new())
	beard_button.text="Wizard beard"
	wizard_hair_button=add(left,CheckBox.new())
	wizard_hair_button.text="Silver waves under hat"
	wizard_hair_button.visible=false
	wizard_hair_button.toggled.connect(func(_on):sync_head())
	beard_button.visible=false
	beard_button.toggled.connect(func(on):parts.SageBeard.visible=on and body_select.selected==1;sync_head())
	action(left,"Leather Armor",equip.bind("Leather"))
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
	var view = add(center,SubViewportContainer.new(),true)
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.stretch = true
	view.gui_input.connect(orbit)
	var vp = add(view,SubViewport.new())
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("202f3b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dbe5f4")
	env.ambient_light_energy = 0.72
	camera = add(vp,Camera3D.new())
	camera.environment = env
	camera.set_cull_mask_value(19,false)
	outline_view=view
	camera.fov = 29
	for side in [1,-1]:
		var light = add(vp,DirectionalLight3D.new())
		light.rotation_degrees = Vector3(-38, -38 if side==1 else 135, 0)
		light.light_energy = 1.16 if side==1 else .85
		light.light_color = Color("ffebcf") if side==1 else Color("c5e2ff")
	var plinth = add(vp,MeshInstance3D.new())
	plinth.mesh = CylinderMesh.new()
	plinth.mesh.height = 0.05
	plinth.mesh.top_radius = 1.1
	plinth.mesh.bottom_radius = 1.14
	plinth.position.y = -0.031
	plinth.material_override = StandardMaterial3D.new()
	plinth.material_override.albedo_color = Color("46525a")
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
	for channel in spec.channels:
		var row = add(right,HBoxContainer.new())
		caption(row,channel[0])
		var picker = add(row,ColorPickerButton.new())
		picker.custom_minimum_size = Vector2(68,30)
		picker.edit_alpha = false
		var ref = surfaces[channel[1][0]][1]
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
	caption(center,"Drag to rotate   \u2022   Scroll to zoom").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice = caption(stack,"",true)
	apply_stature(0)
	equip("Basic")
	setup_faces(pages.Head)
	paint(Color("ebaf87"),"Skin")
	paint(Color("dfb574"),"Hair")
	paint(Color("537772"),"Eyes")
	if FileAccess.file_exists(SAVE): load_character()
	frame("Front")
	play(1,0.0)
	combat_preview.setup(self,nav)

var combat_preview=preload("res://creator/combat_preview.gd").new()
const DEFAULT_INCHES=[64.0,69.5]
var height_slider:HSlider
var height_label:Label
var full_distance=3.98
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
	actor.scale = Vector3.ONE * (height_m / (crown - sole))
	var zoom=camera.position.z/full_distance if camera.position.z>0 else 1.0
	full_distance=(4.55 if gear.get("Helmet")=="WayfarerHat" else 3.98)*maxf(1.0,height_m/1.77)
	if not face_view:
		camera.position.z=full_distance*zoom
		center_body()
	if face_view:
		center_face()

func center_body():
	var y=maxf(.92,height_m*.52)
	camera.position.y=y+.26
	camera.look_at(Vector3(0,y,0))

func center_face():
	var y = height_m*.877
	camera.position.y = y
	camera.look_at(Vector3(0,y,0))


var wardrobe_cycles=preload("res://creator/wardrobe_cycles.gd").new()
var wizard_motion=preload("res://creator/wizard_motion.gd").new()
var wizard_hair_button
var beard_button
var tartan_button
var slit_button
var dress_slits=false
var dress_button
var long_cloth
func switch_body(index, change_hair=true):
	hem_motion.clear()
	var changed = player.assigned_animation.begins_with("Male") != (index==1)
	if cut>=13 and ((change_hair and index!=body_select.selected) or (index==1 and cut>13)):cut=0
	body_select.select(index)
	basic_button.visible=index==0
	briar_button.visible=index==0
	field_button.visible=index==0
	dress_button.visible=index==0
	slit_button.visible=index==0
	tartan_button.visible=index==0
	beard_button.visible=index==1
	wizard_hair_button.visible=index==1
	parts.SageBeard.visible=index==1 and beard_button.button_pressed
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
	if (slot=="Tabard" or (slot=="Tassets" and not scale_equipped)) and gear.get("Torso","") not in ["Harness","StuddedHarness"]:index=0
	if slot=="Belt" and (gear.get("Armor")=="Kestrel" or gear.get("Torso") in ["SylvanTunic","BasicTunic","LinenDress","WizardRobe"]):index=0
	var was_hat=gear.get("Helmet")=="WayfarerHat"
	var was_long=gear.get("Torso") in ["LinenDress","WizardRobe"]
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
		choices.Belt.disabled=body_select.selected==1 or gear.get("Armor","")=="Kestrel"
	if slot=="Helmet" and was_hat!=(gear[slot]=="WayfarerHat"):
		full_distance=(4.55 if not was_hat else 3.98)*maxf(1.,height_m/1.77)
		if not face_view:frame("Front")
	if slot=="Torso" and gear.Torso in ["SylvanTunic","BasicTunic","LinenDress","WizardRobe"] and gear.get("Belt",""):choose(0,"Belt")
	if slot in ["Torso","Armor"]:
		var scale_set=gear.get("Armor","")=="ScaleMail"
		choices.Tabard.disabled=gear.Torso not in ["Harness","StuddedHarness"]
		choices.Tassets.disabled=choices.Tabard.disabled and not scale_set
		for i in range(1,spec.slots.Tassets.size()):
			choices.Tassets.set_item_disabled(i,(spec.slots.Tassets[i]=="ScaleTassets")!=scale_set)
		if choices.Tabard.disabled and gear.get("Tabard",""): choose(0,"Tabard")
		if choices.Tassets.disabled and gear.get("Tassets",""): choose(0,"Tassets")
	if player and slot in ["Cape","Torso"]:
		# Sample the animated skeleton before computing cloth contacts.
		player.process_priority=-1 if gear.get("Cape","") in ["Mantle","SylvanCloak"] or gear.get("Torso","")=="LinenDress" or (body_select.selected==1 and (gear.get("Cape","")!="" or gear.get("Torso","")=="WizardRobe")) else 0
	choices[slot].select(index)
	for id in spec.slots[slot]:
		if id and id!="ScaleTassets" and not mail.LABELS.has(id): parts[id].visible = gear[slot]==id
	if slot=="Armor" and was_mail!=mail.LABELS.has(gear.Armor):switch_motion()
	
	if slot=="Torso" and was_long!=(gear.Torso in ["LinenDress","WizardRobe"]):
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
		dyes[key][0].visible = key not in ["Skin","Eyes","Hair","Ponytail"] and (key!='Sword grip' or parts.Sword==sword_models[0].Sword) and (key!="Base top" or (body_select.selected==0 and gear.get("Armor","")!="Kestrel")) and (key!="Sylvan belt" or gear.get("Armor","")!="Kestrel") and dyes[key][3].any(func(k): return parts[k.get_slice(".",0)].visible)

func equip(key):
	var natural=key=="BriarLinen"
	if natural:key="Briar"
	dress_slits=key=="SlitDress"
	if dress_slits:key="Dress"
	if key in ["Briar","Basic","Field","Dress"] and body_select.selected==1:return
	beard_button.button_pressed=key=="Wizard"
	wizard_hair_button.button_pressed=key=="Wizard"
	if key=="Sylvan":
		if body_select.selected==0:
			pick_face(2)
			select_cut(16)
			paint(Color("c07a3d"),"Hair")
		elif cut==0 and dyes.Hair[1].color.is_equal_approx(Color("dfb574")):
			paint(Color("c07a3d"),"Hair")
		if dyes.Skin[1].color.is_equal_approx(Color("ebaf87")):paint(Color("d89a72"),"Skin")
	if key=="Briar":select_cut(15)
	if key=="Field":select_cut(14)
	for slot in choices:
		var options = spec.slots[slot]
		var id = options[1] if key=="Base" and slot not in ["Hair","Cape","Tassets","Tabard","Helmet","Belt","Armor"] else options[0]
		var selected = spec.get(key.to_lower(),{}).get(slot,id)
		if slot=="Hair" and key in ["Wizard","Dress","Field","Basic","Leather","Studded","Brigandine"]: selected=gear.get("Hair","Hair")
		elif slot=="Hair" and body_select.selected==1: selected="Crop"
		choose(options.find(selected),slot)
	if key=="Briar":
		paint(Color("dfb574" if natural else "563429"),"Hair")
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
		if id=="BasicTunic.Sage" and linen_material:
			linen_material.set_shader_parameter("dye",surfaces[id][0].albedo_color)

	recolor()

func frame(label):
	face_view = label=="Face"
	actor.rotation.y = PI if label=="Back" else 0.0
	camera.position = Vector3(0,1.55,.98) if label=="Face" else Vector3(0,1.18,full_distance)
	if face_view:
		center_face()
	else:
		center_body()

func orbit(event):
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		actor.rotate_y(event.relative.x*0.012)
	if event is InputEventMouseButton and event.pressed and event.button_index in [4,5]:
		camera.position.z = clampf(camera.position.z*(0.9 if event.button_index==4 else 1.1),0.65,8)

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
	var dressed=(gear.get("Torso") in ["LinenDress","WizardRobe"] or mail.LABELS.has(gear.get("Armor",""))) and index in [0,2,3,4]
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
	return Profile.capture({"tartan":tartan_button.button_pressed,"dress_slits":dress_slits,"silver_waves":wizard_hair_button.button_pressed,"beard":beard_button.button_pressed,"zones":zones,"male_face":male_face,"vale":vale,"elf_face":elf_face,"guard_face":guard_face,"portrait":modern,"cut":cut,"id":spec.id,"body":body_select.get_item_text(body_select.selected),"name":title.text,"gear":gear,"colors":colors})

func save_character(path=SAVE):
	var file = FileAccess.open(path,FileAccess.WRITE)
	if not file:
		notice.text = "Could not open save file."
		return
	file.store_string(JSON.stringify(character_profile()))
	file.close()
	notice.text = "Saved locally \u2022 "+title.text

const RETIRED={"Cuirass":"Torso","Surcoat":"Torso","Greaves":"Legs","Hauberk":"Legs","Gauntlets":"Gloves","Sabatons":"Boots","SilverBoots":"Boots","Heater":"Shield"}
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
			zones[sex]["height_in"]=snappedf(clampf(float(saved[sex].get("height_in",DEFAULT_INCHES[sex])),54,78),.5)
			zones[sex]["linked"]=saved[sex].get("linked",true)==true
			zones[sex]["preset"]=clampi(int(saved[sex].get("preset",-1)),-1,PROFILES.size()-1)
			for key in ZONE_NAMES:
				zones[sex][key]=clampi(int(saved[sex].get(key,0)),-100,100)
			if not saved[sex].has("Bust") and sex==0:
				zones[sex].Bust=zones[sex].Chest
				zones[sex].Chest=0
	beard_button.button_pressed=data.get("beard",false)==true
	wizard_hair_button.button_pressed=data.get("silver_waves",beard_button.button_pressed)==true
	tartan_button.set_pressed_no_signal(data.get("tartan",false)==true)
	dress_slits=data.get("dress_slits",false)==true
	male_face=clampi(int(data.get("male_face",0)),0,2)
	vale=data.get("vale",false)==true
	guard_face=data.get("guard_face",false)==true
	elf_face=not guard_face and data.get("elf_face",false)==true
	if guard_face:vale=false
	modern=true # Migrate legacy heads to the fitted portrait.
	cut=int(data.get("cut",0))
	if cut < -1 or cut >= CUTS[0].size():cut=0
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

const PALETTES = {
 "Skin":["ffe0c6","f6c7a4","ebaf87","d89a72","bf825d","a76a49","8c543a","70432e","563123","40251e"],
 "Eyes":["32231e","573828","80573a","977038","747344","406349","537772","607585","42618a","789bae"],
 "Hair":["211b1a","392520","563429","784731","983f24","b96736","ad8254","c07a3d","dfb574","998d80","ddd8cd"]}
const CUTS=[
 ["Wavy bob","Swept pixie","Side-part bob","Bob with bangs","Center part","Curly bob","Long waves","High bun","Ponytail","Single braid","Twin braids","Long curls","Fringed bun","Vale waves","Side braid","High fall","Sylvan waves","Espresso bob"],
 ["Swept waves","Close crop","French crop","High quiff","Curled fringe","Curtains","Side sweep","High crest","Parted curls","Loose waves","Plaited tail","Long waves","Topknot","Tom curls"]]
var library
var atlas
var pages={}
var tabs={}
var swatches={}
var portrait
var locks
var socket
var style_grid
var hair_label
var faces
var cut=0
var modern=true
var male_face=0
var portrait_paused=false
var resume_motion=false
var motion_button
var vale=false
var elf_face=false
var guard_face=false
var guard_style=preload("res://creator/guard_style.gd").new()
var bob_button
var elf_cut
var current=-1
var last_cut=-99
var tiles=[]
var briar_button
var pony_choice
var field_button
var braid_button
var basic_button
var male_curl_icon
var vale_wave_icon
var vale_button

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
	caption(parent,label,true)

func palette(parent,key):
	heading(parent,{"Hair":"HAIR COLOR","Eyes":"EYE COLOR","Skin":"SKIN TONE"}[key])
	var row=add(parent,HBoxContainer.new())
	swatches[key]=[]
	for code in PALETTES[key]:
		var b=action(row,"",paint.bind(Color(code),key))
		b.custom_minimum_size=Vector2(34,35)
		b.tooltip_text=key+"  "+str(swatches[key].size()+1)
		swatches[key].append(b)
		for state in ["normal","hover","pressed","focus"]:
			b.add_theme_stylebox_override(state,box(code,"f5dfaa" if state!="normal" else "43505a",2))

func recolor():
	if not ready_ui:return
	for key in PALETTES:
		for i in swatches[key].size():
			var selected=dyes[key][1].color.to_html(false)==PALETTES[key][i]
			var b=swatches[key][i]
			b.text="\u2713" if selected else ""
			b.add_theme_color_override("font_color",Color.BLACK if Color(PALETTES[key][i]).get_luminance()>.45 else Color.WHITE)
			b.add_theme_stylebox_override("normal",box(PALETTES[key][i],"ffe2a0" if selected else "42505d",3 if selected else 1))
	guard_style.colors(self)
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
			mat.albedo_color=skin*shade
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
const PORTRAIT_SCALE = [[1.030,1.040,1.030,1.030], [.950,.900,.955]]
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

func sync_head():
	if not ready_ui:return
	var sex=body_select.selected
	var prefix="M" if sex else "F"
	var helm=gear.get("Helmet","") not in ["","WayfarerHat"]
	var wizard_hat=gear.get("Helmet","")=="WayfarerHat"
	if locks.has_meta("under_hat") and locks.get_meta("under_hat")!=wizard_hat:last_cut=-99
	locks.set_meta("under_hat",wizard_hat)
	if sex and cut>13:cut=0
	var choice=male_face if sex else (3 if guard_face else (2 if elf_face else int(vale)))
	var still=sex==1 and choice>0
	if still!=portrait_paused:
		portrait_paused=still
		pose.disabled=still
		motion_button.disabled=still
		motion_button.text="Still portrait" if still else "Play / Pause"
		if still:
			resume_motion=player.is_playing()
			player.pause()
		elif resume_motion:player.play()
	if current!=sex+choice*2:
		guard_style.clear_face()
		if portrait:portrait.queue_free()
		if fitted_head:
			zone_sources.erase(fitted_head)
			fitted_head.queue_free()
		zones_dirty=true
		current=sex+choice*2
		fit_head_attachments(sex,choice)
		faces.set_item_text(2,"Tom" if sex else "Sylvan")
		faces.set_item_text(0,"Antonio" if sex else "Scarlett")
		faces.set_item_text(1,"Chris" if sex else "Vale")
		last_cut=-99
		head_colors.clear()
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		if still:
			doc.append_from_buffer(FileAccess.get_file_as_bytes("res://creator/"+["","Chris","Tom"][choice]+"Head.bin"),"",state)
		elif not sex and elf_face:
			doc.append_from_buffer(FileAccess.get_file_as_bytes("res://creator/SylvanHead.bin"),"",state)
		else:
			doc.append_from_buffer(Marshalls.base64_to_raw(library["FVale" if vale and not sex else prefix+"Head"]),"",state)
		portrait=doc.generate_scene(state)
		socket.add_child(portrait)
		for m in portrait.find_children("*","MeshInstance3D",true,false):
			# Antonio has detached lip surfaces in portrait-local metres.
			if current==1 and m.name in ["lip","lower"]:
				m.position.z+=.0022 if m.name=="lip" else .0035
			if m.name in ["Blonde bob","Swept waves"]:
				m.hide()
				continue
			for k in m.mesh.get_surface_count():
				var mat=m.mesh.surface_get_material(k)
				mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				var role=mat.resource_name.get_slice(".",0)
				if role=="skin" or role.begins_with("Jaw tone"):finish_skin(mat)
				elif role in ["lip","lower"]:
					mat.roughness=.58 if role=="lower" else .64
					mat.metallic_specular=.29
				elif role=="brow":finish_hair(mat)
				head_colors.append([mat,mat.resource_name.get_slice(".",0)])
			if m.name=="Std_Skin_Head" or (still and m.name.ends_with("Detail")):
				fitted_head=m
				fit_neck(m,sex,true)
		if current==6:guard_style.fit_face(self)
		apply_stature(sex)
		for i in tiles.size():
			var icon=AtlasTexture.new()
			icon.atlas=atlas
			icon.region=Rect2(i*100,sex*100,100,100)
			tiles[i].icon=icon
			tiles[i].tooltip_text=CUTS[sex][i]
	for i in 2:
		sex_buttons[i].set_pressed_no_signal(i==sex)
	extra_buttons[0].set_pressed_no_signal(cut==-1)
	face_buttons[0].text="Antonio" if sex else "Scarlett"
	face_buttons[1].text="Chris" if sex else "Vale"
	face_buttons[2].text="Tom" if sex else "Sylvan"
	if displayed_sex!=sex:
		vale_button.icon=male_curl_icon if sex else vale_wave_icon
		vale_button.tooltip_text=CUTS[sex][13]
	face_buttons[3].visible=sex==0
	for i in face_buttons.size():
		face_buttons[i].set_pressed_no_signal(i==(choice))
	if displayed_sex!=sex or last_cut!=cut:
		displayed_sex=sex
		style_start=maxi(0,cut-1)
	scroll_styles(0)
	vale_button.button_pressed=cut==13
	if last_cut!=cut:
		last_cut=cut
		hair_colors.clear()
		if guard_style.bob:
			locks.set_surface_override_material(0,null)
			guard_style.bob=null
		loose_motion=false
		locks.mesh=null
		if cut==17:guard_style.fit_hair(self)
		elif (cut>=0 and cut<14) or cut==16 or (cut==15 and wizard_hat):
			if sex and cut==13 and not library.has("MH13"):
				library.MH13=JSON.parse_string(FileAccess.get_file_as_string("res://creator/TomCurl.json"))
			if cut==16 and not library.has("FH16"):
				library.FH16=JSON.parse_string(FileAccess.get_file_as_string("res://creator/SylvanHair.json"))
			var model=library[prefix+"H%02d"%(8 if cut==15 else cut)]
			var pts=PackedVector3Array()
			for i in range(0,model[0].size(),3):
				var lock_point=Vector3(model[0][i],model[0][i+1],model[0][i+2])*.001
				if sex==0 and cut==4:
					var weight=smoothstep(.065,.145,-lock_point.y)*smoothstep(.012,.083,-lock_point.z)
					lock_point.y-=weight*(.051+.012*cos(55.*lock_point.x))
					lock_point.z+=weight*.013
				if sex==0 and cut==16:
					var h=-lock_point.y
					var tip=smoothstep(.025,.175,h)
					var wave=sin(54.*h+lock_point.z*16.+.6)
					var back=1.-smoothstep(-.08,.035,lock_point.z)
					lock_point.x+=sign(lock_point.x)*tip*(.012*wave+.012*back)
					lock_point.z+=tip*(.009*cos(49.*h+lock_point.x*18.)-.008*back)
					lock_point.y-=tip*back*(.033+.014*cos(lock_point.x*63.))
				pts.append(lock_point)
			var mesh=ArrayMesh.new()
			setup_lock_motion(pts,sex)
			if sex and cut==13:loose_motion=false
			if wizard_hat:
				for j in pts.size():
					var p=pts[j]
					var blend=smoothstep(-.035,.055,p.y)
					p.x*=1.-.18*blend
					p.z*=1.-.16*blend
					p.y=minf(p.y,.066+.12*maxf(0.,p.y-.066))
					pts[j]=p
			var swept=sex==1 and cut==0
			# Soften high spots on the swept cut once, when constructing the mesh.
			# Preserve the forehead hairline, ear clearance and short nape.
			var swept_blend={}
			if swept and not wizard_hat:
				for j in pts.size():
					var point=pts[j]
					var edge=smoothstep(.067,.091,absf(point.x))*(1.-smoothstep(-.055,.023,point.y))
					point.x=lerpf(point.x,sign(point.x)*.081,edge*.84)
					pts[j]=point
					var crown=smoothstep(.035,.094,point.y)
					var temple=smoothstep(.060,.089,absf(point.x))*smoothstep(-.081,-.017,point.y)*smoothstep(-.105,-.044,point.z)
					var weight=maxf(crown,temple)
					if weight<=0.:continue
					var radii=Vector3(.096,.131,.119)
					var offset=point-Vector3(0.,-.003,-.012)
					var radius=(offset/radii).length()
					var outward=(offset/(radii*radii)).normalized()
					point-=outward*clampf((radius-1.)*.055,-.0035,.005)*weight
					pts[j]=point
					swept_blend[point]=outward*weight
			var shared_normals={}
			for group in model[1]:
				for tri in range(0,group.size(),3):
					var a=pts[int(group[tri])]
					var b=pts[int(group[tri+1])]
					var d=pts[int(group[tri+2])]
					var normal=(d-a).cross(b-a).normalized()
					for pos in [a,b,d]:shared_normals[pos]=shared_normals.get(pos,Vector3.ZERO)+normal
			for pos in swept_blend:
				var guide=swept_blend[pos]
				var n=shared_normals[pos].normalized()
				if n.dot(guide)>-.28*guide.length():
					shared_normals[pos]=n.lerp(guide.normalized(),.79*guide.length())
			for indices in model[1]:
				if indices.is_empty():continue
				var st=SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for idx in indices.size():
					var id=indices[idx]
					var pos=pts[int(id)]
					if cut==16:st.set_uv(Vector2(float((id>=1130 and id<1209) or (id>=1378 and id<1457)),0.))
					var n=shared_normals[pos].normalized()
					if cut!=16 and not swept:
						var t=idx-idx%3
						var origin=pts[int(indices[t])]
						var face_normal=(pts[int(indices[t+2])]-origin).cross(pts[int(indices[t+1])]-origin).normalized()
						n=face_normal.lerp(n,.84).normalized() if n.dot(face_normal)>.22 else face_normal
					st.set_normal(n)
					st.add_vertex(pos)
				var mat=ShaderMaterial.new()
				mat.shader=loose_shader
				mat.set_shader_parameter("rigid_cut",not loose_motion)
				mat.set_shader_parameter("sylvan",cut==16)
				mat.set_shader_parameter("swept",swept)
				mat.set_shader_parameter("strand_roughness",.56 if cut==16 or swept else .59)
				mat.set_shader_parameter("pivot",(-.076 if sex==0 and cut==10 else -.129) if hair_tied else -.061)
				mat.set_shader_parameter("reach",.115)
				mat.set_shader_parameter("tied",hair_tied)
				hair_colors.append(mat)
				st.set_material(mat)
				st.commit(mesh)
			locks.mesh=mesh
	portrait.visible=modern
	if fitted_head:fitted_head.visible=modern
	parts.Head.visible=not modern
	parts.SageWaves.visible=wizard_hat and sex==1 and wizard_hair_button.button_pressed
	locks.visible=((cut>=0 and cut<14) or cut==16 or (cut==17 and not wizard_hat) or (cut==15 and wizard_hat)) and not helm and not parts.SageWaves.visible
	parts.FieldSideBraid.visible=cut==14 and not helm
	braid_button.set_pressed_no_signal(cut==14)
	pony_choice.set_pressed_no_signal(cut==15)
	elf_cut.set_pressed_no_signal(cut==16)
	bob_button.set_pressed_no_signal(cut==17)
	parts.BriarPony.visible=cut==15 and not helm and not wizard_hat
	choices.Hair.hide()
	if gear.get("Hair",""):parts[gear.Hair].visible=false
	for i in tiles.size():tiles[i].button_pressed=cut==i
	faces.select(choice)
	hair_label.text="HAIRSTYLE   \u00b7   "+("Helmet covers hair" if helm and cut>=0 else (CUTS[sex][cut] if cut>=0 else "Bald"))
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
	img.load_png_from_buffer(Marshalls.base64_to_raw(library.icons))
	atlas=ImageTexture.create_from_image(img)
	var sk=parts.Head.get_parent()
	var anchor=add(sk,BoneAttachment3D.new())
	anchor.bone_name="Head"
	socket=add(anchor,Node3D.new())
	locks=add(socket,MeshInstance3D.new())
	caption(panel,"FACE",true)
	var face_row=add(panel,HBoxContainer.new())
	for i in 3:
		face_buttons.append(choice_button(face_row,["Scarlett","Vale","Tom"][i],pick_face.bind(i)))
	face_buttons.append(choice_button(face_row,"ScaleGuard",pick_face.bind(3)))
	faces=add(panel,OptionButton.new())
	faces.hide()
	faces.add_item("Portrait")
	faces.add_item("Vale")
	faces.add_item("Tom")
	faces.add_item("ScaleGuard")
	faces.item_selected.connect(func(i):
		modern=true
		if body_select.selected==1:
			male_face=i
			if i:
				beard_button.button_pressed=false
				wizard_hair_button.button_pressed=false
				cut=13
		else:
			vale=i==1
			elf_face=i==2
			guard_face=i==3
		sync_head()
		if i==3:
			style_start=14
			scroll_styles(0)
	)
	var styles=panel
	styles.add_theme_constant_override("separation",6)
	add(styles,HSeparator.new())
	hair_label=caption(styles,"",true)
	var strip=add(styles,HBoxContainer.new())
	var prev=action(strip,"\u2039",scroll_styles.bind(-1))
	style_grid=add(strip,HBoxContainer.new(),true)
	style_grid.alignment=BoxContainer.ALIGNMENT_CENTER
	var next=action(strip,"\u203a",scroll_styles.bind(1))
	for arrow in [prev,next]:
		arrow.custom_minimum_size.x=36
		arrow.add_theme_font_size_override("font_size",26)
	prev.tooltip_text="Previous hairstyles"
	next.tooltip_text="Next hairstyles"
	for i in 13:
		var b=action(style_grid,"",select_cut.bind(i))
		b.toggle_mode=true
		b.expand_icon=true
		b.custom_minimum_size=Vector2(74,78)
		b.add_theme_stylebox_override("pressed",box("253748","ffd28c",3))
		tiles.append(b)
	vale_button=action(style_grid,"",select_cut.bind(13))
	var vale_icon=Image.new()
	vale_icon.load_png_from_buffer(Marshalls.base64_to_raw(library.valeThumb))
	vale_wave_icon=ImageTexture.create_from_image(vale_icon)
	var curl_icon=Image.new()
	curl_icon.load_png_from_buffer(FileAccess.get_file_as_bytes("res://creator/TomCurl.bin"))
	male_curl_icon=ImageTexture.create_from_image(curl_icon)
	vale_button.tooltip_text="Vale waves"
	vale_button.toggle_mode=true
	vale_button.expand_icon=true
	vale_button.custom_minimum_size=Vector2(74,78)
	vale_button.add_theme_stylebox_override("pressed",box("253748","ffd28c",3))
	braid_button=action(style_grid,"",select_cut.bind(14))
	var braid_icon=Image.new()
	braid_icon.load_png_from_buffer(Marshalls.base64_to_raw(library.braidThumb))
	braid_button.icon=ImageTexture.create_from_image(braid_icon)
	braid_button.tooltip_text="Side braid"
	braid_button.expand_icon=true
	braid_button.add_theme_stylebox_override("pressed",box("253748","ffd28c",3))
	braid_button.toggle_mode=true
	braid_button.custom_minimum_size=Vector2(74,78)
	pony_choice=action(style_grid,"High\nfall",select_cut.bind(15))
	pony_choice.toggle_mode=true
	pony_choice.custom_minimum_size=Vector2(74,78)
	elf_cut=action(style_grid,"Sylvan\nwaves",select_cut.bind(16))
	elf_cut.toggle_mode=true
	elf_cut.custom_minimum_size=Vector2(74,78)
	bob_button=action(style_grid,"Espresso\nbob",select_cut.bind(17))
	bob_button.toggle_mode=true
	bob_button.custom_minimum_size=Vector2(74,78)
	var extras=add(styles,HBoxContainer.new())
	extra_buttons.append(choice_button(extras,"Bald",select_cut.bind(-1)))
	
	styles.move_child(choices.Hair,styles.get_child_count()-1)
	palette(styles,"Hair")
	palette(styles,"Eyes")
	palette(styles,"Skin")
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
	if cut==16:local=rig_space*sk.get_bone_global_pose(sk.find_bone("Head"))*socket.transform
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
	var length_extra=.106 if CUTS[body_select.selected][cut] in ["Long waves","Long curls","Vale waves","Sylvan waves"] else (.073 if hair_tied else 0.)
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
var face_buttons=[]
var extra_buttons=[]
var style_start=0
var displayed_sex=-1

func choice_button(row,label,callback):
	var b=action(row,label,callback)
	b.size_flags_horizontal=SIZE_EXPAND_FILL
	b.custom_minimum_size.y=38
	b.toggle_mode=true
	b.add_theme_stylebox_override("pressed",box("273d4d","e3be80",2))
	return b

func pick_face(i):
	faces.select(i)
	faces.item_selected.emit(i)

func scroll_styles(step):
	var count=CUTS[body_select.selected].size()
	var last=count-4
	style_start=clampi(style_start,0,last)
	if step!=0:
		style_start=wrapi(style_start+step,0,last+1)
	for i in style_grid.get_child_count():
		style_grid.get_child(i).visible=i>=style_start and i<style_start+4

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
				colors.append(Color(1.,1.-.145*flush,1.-.12*flush))
			arrays[Mesh.ARRAY_COLOR]=colors
			item.mesh.surface_get_material(surface).vertex_color_use_as_albedo=true
			var sums={}
			for i in points.size():sums[points[i]]=sums.get(points[i],Vector3.ZERO)+normals[i]
			for i in points.size():
				var avg=sums[points[i]].normalized()
				if normals[i].dot(avg)>.55:normals[i]=normals[i].lerp(avg,.72).normalized()
		arrays[Mesh.ARRAY_VERTEX]=points
		arrays[Mesh.ARRAY_NORMAL]=normals
		if is_portrait:
			arrays[Mesh.ARRAY_BONES]=bones
			arrays[Mesh.ARRAY_WEIGHTS]=weights
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		output.surface_set_material(surface,item.mesh.surface_get_material(surface))
	item.mesh=output
	if is_portrait:
		item.reparent(sk,false)
		item.transform=Transform3D.IDENTITY
		item.skin=binding
		item.skeleton=NodePath("..")





const ZONE_NAMES=["Shoulders","Chest","Upper arms","Waist","Hips","Thighs","Calves","Build","Frame","Muscularity","Fullness","Leg length","Arm length","Neck","Forearms","Seat","Bust"]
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
var natural
var profile_buttons=[]
var profile_label
var bust_row

func set_profile(index):
	var z=zones[body_select.selected]
	var inches=z.get("height_in",DEFAULT_INCHES[body_select.selected])
	var linked=z.get("linked",true)
	z.clear()
	z.height_in=inches
	z.linked=linked
	var fields=["Frame","Muscularity","Fullness","Leg length","Arm length","Shoulders","Waist","Hips"]
	var values=PROFILES.values()[index]
	for i in fields.size():z[fields[i]]=values[i]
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
	natural=add(page,CheckButton.new())
	natural.text="Maintain natural proportions"
	natural.tooltip_text="Blend regional changes into neighboring areas. Frame and body composition always affect the whole body."
	natural.toggled.connect(func(on): zones[body_select.selected]["linked"]=on;zones_dirty=true)
	heading(page,"GENERAL")
	var height_row=add(page,HBoxContainer.new())
	var label_h=caption(height_row,"Height")
	label_h.size_flags_horizontal=SIZE_FILL
	label_h.custom_minimum_size.x=105
	height_slider=add(height_row,HSlider.new(),true)
	height_slider.min_value=54
	height_slider.max_value=78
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
	for key in ["Frame","Muscularity","Fullness","Leg length","Arm length","Shoulders","Neck","Chest","Bust","Upper arms","Forearms","Waist","Hips","Seat","Thighs","Calves"]:
		if key=="Leg length":heading(page,"PROPORTIONS")
		if key=="Shoulders":heading(page,"UPPER BODY")
		if key=="Waist":heading(page,"MIDSECTION")
		if key=="Thighs":heading(page,"LEGS")
		var row=add(page,HBoxContainer.new())
		if key=="Bust":bust_row=row
		var label=caption(row,"Leg / torso" if key=="Leg length" else key)
		label.size_flags_horizontal=SIZE_FILL
		label.custom_minimum_size.x=105
		var slider=add(row,HSlider.new(),true)
		if key=="Leg length":slider.tooltip_text="Left: longer torso    Right: longer legs    Height stays fixed"
		slider.min_value=-100
		slider.max_value=100
		slider.step=1
		slider.tick_count=3
		slider.ticks_on_borders=true
		slider.custom_minimum_size.y=34
		slider.value_changed.connect(change_zone.bind(key))
		var value=caption(row,"0",true)
		value.size_flags_horizontal=SIZE_FILL
		value.custom_minimum_size.x=48
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var reset=action(row,"\u21ba",change_zone.bind(0,key))
		reset.tooltip_text="Reset "+key.to_lower()
		zone_controls[key]=[slider,value]
	add(page,HSeparator.new())
	action(page,"Reset body",reset_zones)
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
	var index=z.get("preset",2 if z.size()==0 else -1)
	natural.set_pressed_no_signal(z.get("linked",true))
	bust_row.visible=body_select.selected==0
	for key in zone_controls:
		change_zone(z.get(key,0),key)
	mark_profile(index)

func change_zone(value,key):
	mark_profile(-1)
	zones[body_select.selected][key]=int(value)
	zone_controls[key][0].set_value_no_signal(value)
	zone_controls[key][1].text="%+d"%int(value) if value else "0"
	zones_dirty=true

# Work in bind space so every layer gets the same offset at a given point.
func compressed_cap(x:float,h:float,width:float,rise:float,depth:float,size:float)->float:
	var u=(x-.076-.008*size)/(.102*width)
	var t=(h-1.355)/((.145 if h>1.355 else .111)*rise)
	var r=maxf(0.0,1.0-u*u-t*t)
	# Ease the cap boundary and span the centre with taut fabric.
	var cap=sqrt(r)*smoothstep(0,.28,r)
	var bridge=sqrt(maxf(0,1-t*t))*(1.0-smoothstep(.01,.083,x))
	return .078*depth*lerpf(cap,bridge,.78*(1.0-smoothstep(.0,.065,x)))

# All dimensions in the shared bind space. Each peak fades to zero at its joints.
func peak(a:float,lo:float,mid:float,hi:float)->float:
	return smoothstep(lo,mid,a)*(1.-smoothstep(mid,hi,a))

func definition_for(id):
	match id:
		"Harness","StuddedHarness","RidingLegs","StuddedRidingLegs","HideGloves","Tassets","StuddedTassets":return .41
		"RivetCoat","BrigRidingLegs","BrigRidingBoots","RivetGloves":return .24
		"Gambeson","Tabard":return .49
		"Kestrel","WizardRobe","LinenDress","SylvanTunic","BasicTunic","Blouse","FieldBlouse","FieldTailoring","Gathered","FieldGathered","Legs","Torso":return .74
	return 1.

func zone_point(p:Vector3,v:PackedFloat32Array,definition:float)->Vector3:
	var x=absf(p.x)
	var h=p.y
	var q=p
	# Separate muscle peaks from overall volume and soften them under thicker layers.
	var muscle=v[9]*definition*(1.-.42*maxf(0.,v[10]))
	var fullness=v[10]
	var sx=signf(p.x)
	if h>1.16 and h<1.56:
		var cap=peak(x,.144,.24,.355)*peak(h,1.30,1.455,1.565)
		var upper=peak(x,.238,.379,.51)
		var forearm=peak(x,.51,.593,.735)
		var elevation=h-1.433
		var depth=p.z+.036
		q.y+=muscle*(elevation*(.22*cap+.092*upper+.12*forearm)+.009*cap)
		q.z+=muscle*depth*(.16*cap+.13*upper+.13*forearm)
		var trap=peak(x,.03,.098,.219)*peak(h,1.39,1.49,1.56)
		var pec=peak(x,.005,.092,.201)*peak(h,1.236,1.354,1.47)
		var lat=peak(h,1.105,1.302,1.472)*peak(x,.06,.151,.217)
		var back=smoothstep(.018,.112,-p.z)
		q.y+=.018*trap*muscle
		q.x+=sx*.015*lat*muscle
		q.z+=muscle*((.024 if body_select.selected else .011)*pec*smoothstep(.035,.132,p.z)-back*(.016*lat+.012*trap+.009*pec))
	if h>.79 and h<1.31 and x<.25:
		var belly=peak(h,.825,1.026,1.30)*(1.-smoothstep(.09,.245,x))
		q.z+=belly*smoothstep(.02,.125,p.z)*(.038*fullness-.009*muscle)
		q.x+=p.x*.072*fullness*peak(h,.84,1.078,1.30)*(1.-smoothstep(.18,.25,x))
	if h<1.01:
		var axis=x-.109
		var leg=smoothstep(.004,.061,x)
		var quad=peak(h,.495,.69,.881)*leg
		var gastro=peak(h,.14,.351,.496)*leg
		var glute=peak(h,.671,.906,1.01)*peak(x,.0,.099,.219)*smoothstep(.02,.115,-p.z)
		q.x+=sx*axis*muscle*(.098*quad+.085*gastro)
		q.z+=muscle*(.017*quad*smoothstep(.01,.095,p.z)-.016*gastro*smoothstep(.02,.088,-p.z)-.018*glute)
		q.z-=.014*fullness*glute
	var neck=smoothstep(1.447,1.512,h)*(1.-smoothstep(1.543,1.596,h))*(1.-smoothstep(.067,.115,x))
	q.x+=p.x*.12*v[13]*neck
	q.z+=(p.z+.016)*.11*v[13]*neck
	var fore=smoothstep(.494,.60,x)*(1.-smoothstep(.65,.81,x))*smoothstep(1.23,1.34,h)*v[14]
	q.y+=(h-1.43)*.15*fore
	q.z+=(p.z+.039)*.15*fore
	var rear=smoothstep(.675,.851,h)*(1.-smoothstep(.87,1.052,h))*smoothstep(.018,.121,-p.z)
	q.z-=rear*.033*v[15]
	if h>1.0:
		var core=1.0-smoothstep(.17,.285,x)
		var shoulder=smoothstep(1.28,1.44,h)*(1.0-smoothstep(1.49,1.57,h))*smoothstep(.066,.21,x)*(1.0-smoothstep(.115,.215,x))
		q.x+=signf(p.x)*.023*shoulder*v[0]
		var chest=core*smoothstep(1.15,1.33,h)*(1.0-smoothstep(1.38,1.51,h))*v[1]
		if body_select.selected==0:
			# Half ellipsoids with a taller upper arc and a short lower arc.
			# Compress depth and redistribute volume across width and height.
			q.x+=p.x*.082*chest
			q.z+=(p.z+.01)*.073*chest
			var size=v[16]
			var volume=1.0+.72*size
			var width=1.0+.21*size
			var rise=1.0+.105*size
			var depth=volume/(width*rise)
			var front=smoothstep(.005,.115,p.z)
			var side=smoothstep(.035,.145,x)*(1.0-smoothstep(.154,.22,x))
			var support=smoothstep(1.235,1.343,h)*(1.0-smoothstep(1.38,1.505,h))
			var offset=compressed_cap(x,h,width,rise,depth,size)-compressed_cap(x,h,1,1,1,0)
			q.x+=signf(p.x)*support*size*(.025*side*smoothstep(-.058,.05,p.z)+.008*front*smoothstep(0,.08,x))
			q.z+=front*offset
			q.y+=front*support*.007*size
		else:
			q.x+=p.x*.086*chest
			q.z+=(p.z+.01)*(.17 if p.z>0 else .065)*chest
		var arm=smoothstep(.205,.31,x)*(1.0-smoothstep(.38,.515,x))*smoothstep(1.21,1.32,h)*v[2]
		q.y+=(h-1.44)*.195*arm
		q.z+=(p.z+.036)*.195*arm
	# Overall build follows the torso and limb axes without moving joints.
	var build=v[7]
	var body=smoothstep(.655,.89,h)*(1.0-smoothstep(1.385,1.53,h))*(1.0-smoothstep(.19,.31,x))
	q.x+=p.x*.12*build*body
	q.z+=(p.z+.016)*.14*build*body
	var sleeve=smoothstep(.205,.33,x)*(1.0-smoothstep(.56,.76,x))*smoothstep(1.20,1.30,h)*build
	q.y+=(h-1.44)*.13*sleeve
	q.z+=(p.z+.036)*.13*sleeve
	var waist=smoothstep(.93,1.12,h)*(1.0-smoothstep(1.12,1.305,h))*v[3]*(1.0-smoothstep(.205,.3,x))
	var hips=smoothstep(.67,.89,h)*(1.0-smoothstep(.94,1.125,h))*v[4]
	q.x+=p.x*(.15*waist+.13*hips)
	q.z+=(p.z+.014)*(.12*waist+.106*hips)
	if h<.92:
		var thigh=smoothstep(.49,.665,h)*(1.0-smoothstep(.75,.92,h))*v[5]
		var calf=smoothstep(.155,.33,h)*(1.0-smoothstep(.36,.495,h))*v[6]
		var limb=.148*thigh+.165*calf+.14*build*smoothstep(.14,.34,h)*(1.0-smoothstep(.7,.91,h))
		q.x+=(p.x-signf(p.x)*.109)*limb*smoothstep(.008,.08,x)
		q.z+=(p.z+.019)*limb
	return q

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
	var skin=material.resource_name.get_slice(".",0)=="face" or material.resource_name.ends_with(".face")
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

func apply_zones():
	zones_dirty=false
	mail.sync(self)
	var skeleton_scale=(actor.global_transform.affine_inverse()*shoulder_width.get_skeleton().global_transform).basis.x.length()

	var v=PackedFloat32Array()
	var neutral=true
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
		v[4]+=.14*v[3]
	v[0]+=.52*frame+.14*muscle
	v[1]+=.38*frame+.42*muscle+.25*fat
	v[2]+=.56*muscle+.42*fat
	v[3]+=.17*frame+.86*fat
	v[4]+=.30*frame+.39*fat
	v[5]+=.36*muscle+.55*fat
	v[6]+=.39*muscle+.22*fat
	v[7]+=.30*frame+.43*fat+.12*muscle
	v[13]+=.35*frame+.38*muscle+.16*fat
	v[14]+=.25*frame+.56*muscle+.17*fat
	v[15]+=.37*muscle+.46*fat
	v[16]+=.23*fat
	for i in v.size():v[i]=clampf(v[i],-1.,1.)
	shoulder_width.amount=.031*v[0]/skeleton_scale
	shoulder_width.pelvis=(.009*frame+.008*v[4])/skeleton_scale
	shoulder_width.stride=.055*v[11]
	shoulder_width.reach=.068*v[12]
	# The mask reads these meshes even when their clothing slot is occupied.
	var outline_sources=["BaseTorso","BaseLegs"] if outline_button.button_pressed else []
	for slot in ["Armor","Torso","Legs","Belt","Boots","Tassets","Tabard","Pouches","Cape","Gloves","FieldTailoring","FieldSideBraid","PortraitNeck"]+mail.layers.keys()+outline_sources:
		if slot=="Armor" and mail.current:continue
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
		if prev and item.mesh==prev[1] and prev[2]==v and prev[3]==fit_key:continue
		var tailor=body_select.selected==0 and id in FEMALE_FIT
		var neckline=body_select.selected==0 and NECKLINE_FIT.has(id)
		if neutral and not tailor and not neckline and not cut_for and item.mesh==original:continue
		var result=original
		if not neutral or tailor or neckline or cut_for:
			result=ArrayMesh.new()
			for i in original.get_blend_shape_count():result.add_blend_shape(original.get_blend_shape_name(i))
			result.blend_shape_mode=original.blend_shape_mode
			for s in original.get_surface_count():
				var data=original.surface_get_arrays(s)
				var bind_points=data[Mesh.ARRAY_VERTEX]
				if base_fit and original.surface_get_material(s).resource_name=="Black jersey":
					base_under_armor(data)
				if neckline:neckline_fit(data,id,item.get_surface_override_material(s),v[16])
				var points=data[Mesh.ARRAY_VERTEX]
				var shapes=original.surface_get_blend_shape_arrays(s)
				for i in points.size():
					var p=points[i]
					if cut_for:p=kestrel_cut(p,cut_for)
					points[i]=zone_point(female_fit(p,id) if tailor else p,v,definition)
					if slot=="PortraitNeck" and p.y>1.596:points[i]=p
					if id=="BaseTorso" and p.y<1.067:
						var tucked=points[i]
						tucked.z-=.013*(1.0-smoothstep(1.02,1.067,p.y))*smoothstep(.04,.09,p.z)
						points[i]=tucked
					if original.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:
						for shape in shapes:shape[Mesh.ARRAY_VERTEX][i]+=points[i]-bind_points[i]
				data[Mesh.ARRAY_VERTEX]=points
				if tailor and id=="BaseLegs":
					var normals=data[Mesh.ARRAY_NORMAL]
					var indices=data[Mesh.ARRAY_INDEX]
					var sums=PackedVector3Array()
					sums.resize(points.size())
					for t in range(0,indices.size(),3):
						var a=points[indices[t]]
						var face=(points[indices[t+2]]-a).cross(points[indices[t+1]]-a)
						for k in 3:sums[indices[t+k]]+=face
					for i in bind_points.size():
						var p=bind_points[i]
						var fade=smoothstep(.797,.832,p.y)*(1.-smoothstep(1.,1.053,p.y))*smoothstep(.025,.079,-p.z)
						if fade>0. and not sums[i].is_zero_approx():
							normals[i]=normals[i].lerp(sums[i].normalized(),fade).normalized()
					data[Mesh.ARRAY_NORMAL]=normals
					# The wool always covers the top three shorts rings (above .996 m).
					# Omit just their triangles from this outfit's derived mesh. Keep
					# the original hip silhouette and both knee shapes intact.
					if tucked_waist and original.surface_get_material(s).resource_name=="Black jersey":
						var visible_indices=PackedInt32Array()
						for t in range(0,indices.size(),3):
							var a=indices[t]
							var b=indices[t+1]
							var h=indices[t+2]
							if minf(bind_points[a].y,minf(bind_points[b].y,bind_points[h].y))<.995:
								visible_indices.append(a)
								visible_indices.append(b)
								visible_indices.append(h)
						data[Mesh.ARRAY_INDEX]=visible_indices
				# Retain custom float channels (including armor panel coordinates) during refits.
				result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,shapes,{},original.surface_get_format(s))
				result.surface_set_material(s,original.surface_get_material(s))
		var materials=[]
		for s in original.get_surface_count():materials.append(item.get_surface_override_material(s))
		item.mesh=result
		for s in materials.size():item.set_surface_override_material(s,materials[s])
		zone_sources[item]=[original,result,v,fit_key]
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
