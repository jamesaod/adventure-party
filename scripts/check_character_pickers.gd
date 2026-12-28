extends SceneTree
# Validate actual creator controls and dye propagation without modifying the save.
var failures=[]

func _initialize():
	create_timer(90).timeout.connect(func():quit(2))
	go.call_deferred()

func check_dye(c,expected):
	if c.dyes.Hair[1].color.to_html(false)!=expected:
		failures.append(["swatch",c.current,c.cut,expected])
	if c.cut>=18:
		var tint=c.locks.get_active_material(0).get_shader_parameter("tint")
		if tint.to_html(false)!=expected:failures.append(["tint",c.cut,tint,expected])

func check_strip(c,row,expected):
	var strip=c.strips[row]
	var visited=[]
	if strip.buttons.keys()!=expected:failures.append(["ids",row,strip.buttons.keys()])
	var old=[c.cut,c.current,c.dyes.Hair[1].color]
	var box=strip.buttons[expected[0]].get_parent().get_parent()
	for i in expected.size():
		var shown=strip.buttons.keys().filter(func(k):return strip.buttons[k].visible)
		if shown.size()!=mini(4,expected.size()):failures.append(["strip",row,shown])
		for id in shown:
			if not visited.has(id):visited.append(id)
			var b=strip.buttons[id]
			if b.text!="":failures.append(["text preset",row,id])
			if not b.icon or b.icon.get_image().get_used_rect().size.y<50:failures.append(["empty",row,id])
		box.get_child(-1).pressed.emit()
	var start=strip.start
	box.get_child(0).pressed.emit()
	if strip.start!=wrapi(start-1,0,expected.size()):failures.append("previous")
	box.get_child(-1).pressed.emit()
	if visited.size()!=expected.size() or not visited.all(func(k):return k in expected):failures.append(["options",visited,expected])
	if old!=[c.cut,c.current,c.dyes.Hair[1].color]:failures.append("scroll changed selection")

func go():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_head_review()
	var c=app.screen.get_child(-1)
	for i in 4:await process_frame
	check_strip(c,0,[6,4,5,7,8])
	check_strip(c,1,[20,18,19,21,22])
	# Selecting a head must not apply character-specific color presets.
	c.swatches.Skin[8].pressed.emit()
	c.swatches.Eyes[1].pressed.emit()
	c.swatches.Lips[7].pressed.emit()
	var selected_colors=c.character_profile().colors
	for swatch in [8,1,4]:
		c.swatches.Hair[swatch].pressed.emit()
		var dye=c.PALETTES.Hair[swatch]
		for h in [8,6,4,5,7]:
			var old=c.cut
			c.face_buttons[h].pressed.emit()
			for key in ["Skin","Eyes","Lips"]:
				if "#"+c.dyes[key][1].color.to_html(false)!=selected_colors[key]:failures.append(["color reset",h,key])
			if c.cut!=old:failures.append(["cut reset",h])
			for k in [19,20,18,22,21]:
				c.cut_buttons[k].pressed.emit()
				if c.cut!=k or c.current!=2*h:failures.append(["pair",h,k])
				check_dye(c,dye)
			await process_frame
		c.select_cut(-1) # Existing bald profiles still load without a preset.
		if c.cut!=-1 or c.locks.visible:failures.append("bald")
		c.cut_buttons[20].pressed.emit()
		check_dye(c,dye)
	for outfit in ["Briar","Field","Sylvan","Base"]:
		c.equip(outfit)
		if c.cut!=20 or c.current!=14:failures.append(["outfit",outfit])
		check_dye(c,c.PALETTES.Hair[4])
	c.switch_body(1)
	await process_frame
	check_strip(c,0,[3,4])
	check_strip(c,2,[0,1,2])
	check_strip(c,1,[14,15])
	c.cut_buttons[14].pressed.emit()
	for h in c.MALE_HEADS:
		c.face_buttons[h].pressed.emit()
		if c.cut!=14:failures.append("male hair changed")
	c.switch_body(0)
	if c.current!=14 or c.cut!=20:failures.append("body switch")
	check_dye(c,c.PALETTES.Hair[4])
	c.face_buttons[8].pressed.emit()
	c.cut_buttons[22].pressed.emit()
	var crown=JSON.parse_string(JSON.stringify(c.character_profile()))
	c.switch_body(1)
	c.face_buttons[4].pressed.emit()
	c.cut_buttons[15].pressed.emit()
	c.strips[2].buttons[2].pressed.emit()
	c.paint(Color("784731"),"Hair")
	var profile=JSON.parse_string(JSON.stringify(c.character_profile()))
	for head in c.MALE_HEADS:
		c.pick_face(head)
		for cut in [-1,14,15]:
			c.select_cut(cut)
			if not c.facial_hair.visible or not c.facial_hair.mesh or c.parts.SageBeard.visible or c.parts.BriarPony.visible:failures.append(["beard",head,cut])
			if c.facial_hair.get_active_material(0).get_shader_parameter("tint").to_html(false)!="784731":failures.append("beard dye")
	c.equip("Leather")
	if not c.facial_hair.visible:failures.append("beard outfit")
	c.strips[2].buttons[0].pressed.emit()
	if c.facial_hair.visible or c.parts.SageBeard.visible:failures.append("shaved")
	c.strips[2].buttons[1].pressed.emit()
	if c.facial_hair.visible or not c.parts.SageBeard.visible:failures.append("wizard")
	if not c.apply_character_profile(crown) or c.current!=16 or c.cut!=22 or c.beard_panel.visible or c.facial_hair.visible:failures.append("Crown restore")
	if not c.apply_character_profile(profile) or c.current!=9 or c.cut!=15 or not c.facial_hair.visible:failures.append("Chiseled restore")
	c.switch_body(0)
	if c.facial_hair.visible or c.parts.SageBeard.visible:failures.append("body leak")
	c.switch_body(1)
	if not c.facial_hair.visible or c.beard_style!=2:failures.append("body restore")
	profile.erase("beard_style")
	for legacy in [true,false]:
		profile.beard=legacy
		if not c.apply_character_profile(profile) or c.parts.SageBeard.visible!=legacy or c.facial_hair.visible:failures.append(["legacy beard",legacy])
	await process_frame
	for id in [0,1,2,99]:
		var old=profile.duplicate(true)
		old.male_face=id
		old.cut=13
		old.silver_waves=true
		if not c.apply_character_profile(old) or c.current!=7 or c.cut!=14 or old.cut!=13:failures.append(["retired male",id])
	c.equip("Wizard")
	if c.parts.SageWaves.visible or c.cut!=14:failures.append("hat override")
	for id in [14,15,17,-1]:
		var old=crown.duplicate(true)
		old.imported_face=-1
		old.guard_face=true
		old.cut=id
		if not c.apply_character_profile(old) or c.current!=12 or c.cut!=(-1 if id==-1 else 20) or c.parts.FieldSideBraid.visible or c.parts.BriarPony.visible:failures.append(["retired female",id])
	for id in [4,5]:
		c.pick_face(id)
		var saved=c.character_profile()
		c.pick_face(8)
		if not c.apply_character_profile(saved) or c.current!=2*id:failures.append(["flags",id])
	print("PICKERS 17 thumbnails, 75 dye pairs, 4 outfits, male and female. Failures ",failures)
	quit(int(not failures.is_empty()))
