extends SceneTree
# Local, opt-in atelier. Original GLBs and town saves are never modified.
var path=OS.get_environment("AP_FOLK").replace("\\","/")+"/"
var data
var stage=Node3D.new()
var cam=Camera3D.new()
var opts=OS.get_cmdline_user_args()
var library={}
var hero
var idx=0
var outfit=[]
var dye=""
var walking=false
var zoom=2.46
var aim=.94
var spin=.28
var ui=CanvasLayer.new()
var controls=[]
var title=Label.new()
var recipe=Label.new()
var keys=["top","bottom","collar","belt","boots"]
var panel
var shot_mode=false
var target

func _initialize():
	call_deferred("setup")

func read_model(file):
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_file(path+file,state)
	assert(err==OK,file)
	var model=doc.generate_scene(state)
	var material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.94
	for m in model.find_children("*","MeshInstance3D",true,false):
		m.material_override=material
	return model

func setup():
	data=JSON.parse_string(FileAccess.get_file_as_string(path+"catalog.json"))
	target=root
	if "--folk-check" in opts and data.people.size()==16:
		target=SubViewport.new()
		target.size=Vector2i(1760,2400)
		target.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(target)
	target.add_child(stage)
	target.msaa_3d=Viewport.MSAA_4X
	stage.add_child(cam)
	cam.make_current()
	cam.set_orthogonal(2.5,.01,55.)
	cam.position=Vector3(0,1,8)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("243238")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e3edff")
	env.ambient_light_energy=.40
	cam.environment=env
	for def in [[-42,-34,1.49,"ffecd3"],[-25,138,1.62,"fff0d9"],[-20,48,.42,"d9e5ff"]]:
		var sun=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(def[0],def[1],0)
		sun.light_energy=def[2]*.72
		sun.light_color=Color(def[3])
		stage.add_child(sun)
	target.add_child(ui)
	if "--folk-check" in opts:
		shot_mode=true
		await sheet()
		quit()
		return
	if "--folk-street" in opts:
		shot_mode=true
		await street()
		quit()
		return
	make_ui()
	show_person(0)
	await process_frame
	position_cam()
	if "--folk-ui-check" in opts:
		controls[0].item_selected.emit(4)
		controls[1].item_selected.emit(1)
		controls[6].item_selected.emit(5)
		toggle_motion()
		await capture("Atelier")
		export_glb()
		for j in 150:
			await process_frame
			if export_pid<0:break
		print("UI test ",recipe.text)
		quit()

func person(d):
	var model=read_model(d.id+"-"+d.name+".glb")
	var avatar=Node3D.new()
	avatar.add_child(model)
	return avatar

func play(avatar,clip,time=0.,paused=false):
	var player=avatar.find_children("*","AnimationPlayer",true,false)[0]
	assert(player.has_animation(clip))
	var anim=player.get_animation(clip)
	anim.loop_mode=Animation.LOOP_LINEAR
	player.play(clip)
	player.seek(time,true)
	if paused:player.pause()

func capture(file):
	for j in 6:await process_frame
	await RenderingServer.frame_post_draw
	target.get_texture().get_image().save_png(path+file+".png")
	print("Saved ",file)

func label_at(value,x,y,width,size_px,color):
	var lab=Label.new()
	lab.text=value
	lab.position=Vector2(x,y)
	lab.size.x=width
	lab.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	lab.add_theme_color_override("font_color",Color(color))
	lab.add_theme_font_size_override("font_size",size_px)
	ui.add_child(lab)
	return lab

func sheet():
	var count=data.people.size()
	var cols=4 if count==16 else 2
	var rows=ceili(float(count)/cols)
	var canvas=target.get_visible_rect().size
	var step=canvas.y/rows
	var cw=canvas.x/cols
	cam.size=2.6*rows
	cam.position=Vector3(0,0,9)
	var actors=[]
	for i in count:
		var d=data.people[i]
		var avatar=person(d)
		stage.add_child(avatar)
		var row=floori(float(i)/cols)
		avatar.position=Vector3((i%cols-(cols-1)*.5)*cw*cam.size/canvas.y,((rows-1)*.5-row)*2.6-.79,0)
		avatar.rotation.y=.31 if i%2==0 else -.31
		play(avatar,"Idle",.28+i*.08,true)
		actors.append(avatar)
		var left=cw*(i%cols)
		label_at(d.id+"    "+d.name+"   ·   "+d.job,left,step*(row+.838),cw,int(step*.047),"f1dfbe")
		for j in 7:
			var chip=ColorRect.new()
			chip.color=Color(data.palettes[d.dye][j])
			chip.size=Vector2(cw*.063,step*.018)
			chip.position=Vector2(left+cw*(.5+(j-3.5)*.067),step*(row+.922))
			ui.add_child(chip)
	await capture("Stormbloom-residents")
	for i in count:
		actors[i].rotation.y=PI+.28
		play(actors[i],"Walk",.09+i*.078,true)
	await capture("Reverse")
	for i in count:
		actors[i].rotation.y=.66
		play(actors[i],"Walk",.15+i*.09,true)
	await capture("Stride")
	if count==2:
		for i in 2:
			actors[i].rotation.y=0.
			var ap=actors[i].find_children("*","AnimationPlayer",true,false)[0]
			ap.stop()
			actors[i].find_children("*","Skeleton3D",true,false)[0].reset_bone_poses()
		ui.visible=false
		cam.size=1.28
		cam.position.y=.48
		await capture("Bind")
		cam.position.y=.51
		cam.rotation.x=-.46
		cam.position.z=1.3
		cam.position.y=1.21
		await capture("Hands")
		cam.rotation.x=.48
		cam.position.y=-.15
		await capture("Palms")
		for actor in actors:
			var sk=actor.find_children("*","Skeleton3D",true,false)[0]
			for digit in ["index","middle","ring","pinky","thumb"]:
				for side in ["l","r"]:
					for j in 3:
						var n=sk.find_bone("%s_0%d_%s"%[digit,j+1,side])
						var angle=[.96,1.23,.74][j] if digit!="thumb" else [.47,.54,.5][j]
						sk.set_bone_pose_rotation(n,sk.get_bone_pose_rotation(n)*Quaternion(Vector3.BACK,angle))
		await capture("Grip")
	await check_swaps(actors)

# Parts can have additional hair bones. Remap skin bindings by name on every
# wearer, never assume a fixed bone order or load a second animated skeleton.
func equip(avatar,d,look,palette):
	if not library.has(d.sex):
		var bank=read_model(d.sex+"-wardrobe.glb")
		var parts={}
		var rig=bank.find_children("*","Skeleton3D",true,false)[0]
		for m in bank.find_children("*","MeshInstance3D",true,false):
			if m.name=="Identity":continue
			var names=[]
			for j in m.skin.get_bind_count():names.append(rig.get_bone_name(m.skin.get_bind_bone(j)))
			parts[str(m.name)]=[m.mesh,m.skin,names]
		library[d.sex]=parts
		bank.free()
	var rig=avatar.find_children("*","Skeleton3D",true,false)[0]
	for m in avatar.find_children("*","MeshInstance3D",true,false):
		if m.name!="Identity":m.free()
	for j in keys.size():
		if keys[j]=="collar" and int(look[j])==0:continue
		var key=keys[j]+"_"+str(look[j])
		var part=library[d.sex][key]
		var item=MeshInstance3D.new()
		item.name=key
		item.mesh=part[0]
		var skin=part[1].duplicate()
		for n in skin.get_bind_count():
			var bone=rig.find_bone(part[2][n])
			# Unused hair and beard attachments differ between the source heads.
			if bone<0:
				assert(not (n in item.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]))
				bone=rig.find_bone("head")
			skin.set_bind_bone(n,bone)
		item.skin=skin
		item.skeleton=NodePath("..")
		rig.add_child(item)
	recolor(avatar,d,palette)

var dye_shader=Shader.new()
func recolor(avatar,d,palette):
	if dye_shader.code=="":
		dye_shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec3 swatches[8];
varying vec3 dye;
void vertex(){
	int i=clamp(int(UV.x*8.0),0,7);
	dye=swatches[i]*UV.y*2.0;
}
void fragment(){ALBEDO=dye; ROUGHNESS=.93;}"""
	var mat=ShaderMaterial.new()
	mat.shader=dye_shader
	var swatches=PackedVector3Array()
	for hue in data.palettes[palette]+[d.skin]:
		var c=Color(hue).srgb_to_linear()
		swatches.append(Vector3(c.r,c.g,c.b))
	mat.set_shader_parameter("swatches",swatches)
	for m in avatar.find_children("*","MeshInstance3D",true,false):
		if m.name!="Identity":m.material_override=mat

func check_swaps(actors):
	if actors.size()!=16:return
	var count=0
	for i in actors.size():
		var d=data.people[i]
		for k in 6:
			var look=[]
			for slot in keys: look.append((i+k)%data.slots[slot].size())
			equip(actors[i],d,look,data.palettes.keys()[(i+k)%12])
			count+=1
		actors[i].rotation.y=-.26
		play(actors[i],"Idle",.31,true)
	for node in ui.get_children():node.hide()
	await capture("Wardrobe-test")
	print("Outfit assemblies ",count)

func street():
	stage.free()
	var town=load("res://storm_city.gd").new()
	root.add_child(town)
	await physics_frame
	town.start_view(0)
	town.hud.hide()
	await physics_frame
	var p=town.cam.global_position
	var along=-town.cam.global_basis.z
	along.y=0.
	along=along.normalized()
	var side=town.cam.global_basis.x
	for i in 6:
		var d=data.people[[0,8,7,12,3,9][i]]
		var actor=person(d)
		town.add_child(actor)
		var pos=p+along*[3.18,3.46,6.4,7.2,9.7,8.5][i]+side*[-1.17,1.18,-3.6,3.1,.74,-.22][i]
		actor.position=Vector3(pos.x,.104,pos.z)
		actor.rotation.y=atan2(-along.x,-along.z)+[.86,-.85,.61,PI,PI,-.54][i]
		play(actor,"Idle" if i<2 else "Walk",.13+i*.087,true)
	town.pitch=-.088
	await capture("Market")

var swatches=[]
var preview_button=Button.new()
var dragging=false
var export_button=Button.new()
var export_pid=-1
var export_name=""
var bar=VBoxContainer.new()
var initial=0.0

func styled_box(bg,radius):
	var style=StyleBoxFlat.new()
	style.bg_color=Color(bg)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(8.)
	return style

func make_ui():
	panel=PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size.x=342
	panel.add_theme_stylebox_override("panel",styled_box("142127",0))
	ui.add_child(panel)
	var margin=MarginContainer.new()
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,12)
	panel.add_child(margin)
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_theme_constant_override("separation",10)
	scroll.add_child(bar)
	var heading=Label.new()
	heading.text="S T O R M B L O O M     /     W A R D R O B E"
	heading.add_theme_color_override("font_color",Color("cfb682"))
	heading.add_theme_font_size_override("font_size",13)
	bar.add_child(heading)
	title.add_theme_font_size_override("font_size",27)
	title.add_theme_color_override("font_color",Color("f8ecd6"))
	bar.add_child(title)
	var residents=[]
	for d in data.people:residents.append(d.id+"   "+d.name+" · "+d.job)
	dropdown("Resident",residents,-1)
	bar.add_child(HSeparator.new())
	var captions=["Upper body","Lower body","Neck","Waist","Footwear"]
	for i in keys.size():dropdown(captions[i],data.slots[keys[i]],i)
	bar.add_child(HSeparator.new())
	dropdown("Dye palette",data.palettes.keys(),5)
	var strip=HBoxContainer.new()
	bar.add_child(strip)
	for j in 7:
		var swatch=ColorRect.new()
		swatch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		swatch.custom_minimum_size.y=20
		strip.add_child(swatch)
		swatches.append(swatch)
	bar.add_child(HSeparator.new())
	var row=HBoxContainer.new()
	bar.add_child(row)
	for btn in [preview_button,Button.new(),Button.new()]:
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y=39
		row.add_child(btn)
	preview_button.text="Walk"
	preview_button.pressed.connect(toggle_motion)
	row.get_child(1).text="Shuffle"
	row.get_child(1).pressed.connect(shuffle)
	row.get_child(2).text="Reset"
	row.get_child(2).pressed.connect(reset_look)
	export_button.text="Export dressed GLB"
	export_button.custom_minimum_size.y=42
	export_button.add_theme_color_override("font_color",Color("edcc91"))
	export_button.pressed.connect(export_glb)
	bar.add_child(export_button)
	recipe.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recipe.custom_minimum_size=Vector2(260,51)
	recipe.add_theme_font_size_override("font_size",14)
	recipe.add_theme_color_override("font_color",Color("bdd4ce"))
	bar.add_child(recipe)
	var hint=Label.new()
	hint.text="Drag to turn   ·   Scroll to zoom"
	hint.add_theme_font_size_override("font_size",14)
	bar.add_child(hint)
	root.title="Stormbloom  /  Wardrobe"
	root.min_size=Vector2i(780,600)
	root.size_changed.connect(position_cam)
	root.window_input.connect(camera_input)

func reset_look():
	spin=.28
	aim=.94
	zoom=2.46
	show_person(idx)

func camera_input(event):
	if event is InputEventMouseButton and event.pressed and event.position.x>panel.size.x:
		var previous=zoom
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(.62,zoom-.16)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(4.,zoom+.16)
		aim+= (.5-event.position.y/root.get_visible_rect().size.y)*(previous-zoom)
		var shift=maxf(0.,1.17-.5*zoom)
		aim=clampf(aim,.94-shift,.94+shift)
		position_cam()
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:quit()

func dropdown(caption,choices,i):
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	if i>=0:
		var label=Label.new()
		label.text=caption
		label.custom_minimum_size.x=103
		label.add_theme_font_size_override("font_size",15)
		row.add_child(label)
	var opt=OptionButton.new()
	opt.custom_minimum_size.y=39
	opt.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	opt.fit_to_longest_item=false
	opt.add_theme_stylebox_override("normal",styled_box("283c43",5))
	for s in choices:opt.add_item(s)
	opt.item_selected.connect(choose.bind(i))
	row.add_child(opt)
	bar.add_child(row)
	controls.append(opt)

func position_cam():
	var extent=root.get_visible_rect().size
	cam.size=zoom
	cam.position=Vector3(-panel.size.x*.5*zoom/extent.y,aim,8)

func refresh():
	controls[0].select(idx)
	for i in 5:controls[i+1].select(outfit[i])
	controls[6].select(data.palettes.keys().find(dye))
	for j in 7:swatches[j].color=Color(data.palettes[dye][j])
	var code=""
	for v in outfit:code+=str(v)
	recipe.text=data.people[idx].id+"   /   "+code+"   /   "+dye
	position_cam()

func show_person(i):
	idx=i
	if hero:hero.free()
	var d=data.people[i]
	hero=person(d)
	stage.add_child(hero)
	hero.rotation.y=spin
	title.text=d.name+"   ·   "+d.job
	outfit=[]
	for j in 5:outfit.append(int(d.look[j]))
	dye=d.dye
	play(hero,"Walk" if walking else "Idle")
	refresh()

func toggle_motion():
	walking=not walking
	play(hero,"Walk" if walking else "Idle")
	preview_button.text="Idle" if walking else "Walk"

func choose(n,i):
	if i==-1:
		show_person(n)
		return
	if i==5:dye=data.palettes.keys()[n]
	else:outfit[i]=n
	equip(hero,data.people[idx],outfit,dye)
	refresh()

func shuffle():
	for i in 5:outfit[i]=randi()%data.slots[keys[i]].size()
	dye=data.palettes.keys().pick_random()
	equip(hero,data.people[idx],outfit,dye)
	refresh()

func export_glb():
	var code=""
	for v in outfit:code+=str(v)
	var id=data.people[idx].id
	export_name=id+"-"+code+"-"+dye+".glb"
	var app=OS.get_environment("AP_FOLK_NODE")
	var builder=path.path_join("../../scripts/storm-folk.mjs").simplify_path()
	if not FileAccess.file_exists(app) or not FileAccess.file_exists(builder):
		recipe.text="Open with the wardrobe launcher to export."
		return
	export_pid=OS.create_process(app,[builder,"--fit",id,code,dye])
	if export_pid<0:
		recipe.text="Could not start the exporter."
		return
	export_button.disabled=true
	recipe.text="Fitting "+export_name

func _process(_delta):
	if export_pid>=0 and not OS.is_process_running(export_pid):
		if OS.get_process_exit_code(export_pid)==0 and FileAccess.file_exists(path+export_name):
			recipe.text="Saved "+export_name
			if not "--folk-ui-check" in opts:OS.shell_show_in_file_manager(path+export_name)
		else:recipe.text="Export failed. Check the local log."
		export_button.disabled=false
		export_pid=-1
	if hero and not shot_mode:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var x=root.get_mouse_position().x
			if dragging:spin+=(x-initial)*.012
			elif x>panel.size.x:dragging=true
			initial=x
		else:dragging=false
		hero.rotation.y=spin
	return false

