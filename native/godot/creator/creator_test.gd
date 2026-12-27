extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	await process_frame
	for b in app.screen.find_children("*","Button",true,false):
		if b.text=="Character Creator": b.pressed.emit()
	await process_frame
	var c=app.screen.get_child(-1)
	print("CREATOR ",app.screen_id," ",c.parts.size()," ",c.dyes.size()," ",c.player.get_animation_list())
	for index in [0,1]:
		c.switch_body(index)
		c.choose(c.spec.slots.Torso.find("Gambeson"),"Torso")
		assert(c.parts.Gambeson == c.variants[index].Gambeson and c.parts.Gambeson.visible)
		assert(not c.parts.BaseTorso.visible and not c.variants[1-index].Gambeson.visible)
		c.equip("Leather")
		assert(c.parts.HideGloves.visible and c.body_select.selected==index)
		for piece in ["RidingLegs","RidingBoots"]:
			assert(c.parts[piece].visible and c.parts[piece]==c.variants[index][piece])
		assert(c.gear.Tassets=="Tassets")
		c.choose(1,"Tabard")
		assert(c.parts.Tabard.visible and c.parts.Tabard==c.variants[index].Tabard)
		assert(c.parts.Tassets.visible and c.parts.Tassets==c.variants[index].Tassets and not c.variants[1-index].Tassets.visible)
		assert(c.parts.Harness==c.variants[index].Harness and c.parts.Harness.visible)
		assert(not c.parts.Gambeson.visible and not c.variants[1-index].Harness.visible)
		assert(c.parts.Legs == c.variants[index].Legs)
		assert(c.parts.Legs.mesh.get_surface_count()==1)
		assert(c.parts.Legs.mesh.surface_get_material(0).resource_name==["Legs.pants","MaleLegs.pants"][index])
		var height = (c.fitted_head.mesh.get_aabb().end.y - c.parts.Feet.mesh.get_aabb().position.y) * c.actor.scale.y
		print("Barefoot height (m) ",height)
		assert(abs(height - [1.6256,1.7653][index]) < 0.0001)
	c.equip("Base")
	assert(c.parts.Crop.visible and c.parts.BaseTorso.visible)
	for slot in c.spec.maleParts:
		assert(c.parts[slot]==c.variants[1][slot] and not c.variants[0][slot].visible)
	assert(not c.spec.has("rose") and not c.spec.has("knight"))
	for key in ["Base","Rowan"]:
		c.equip(key)
		print(key,c.parts.Mantle.visible,c.parts.Head.visible)
	print("CREATOR morph ",c.parts.Auburn.find_blend_shape_by_name("NoCape")," layout ",c.size," viewport ",c.camera.get_viewport().size)
	c.choose(1,"Cape")
	for key in c.dyes:c.paint(Color.RED,key)
	assert(c.parts.size()==42 and c.dyes.size()==61 and c.parts.Mantle.visible)
	assert(c.surfaces["Mantle.wine"][0].albedo_color.is_equal_approx(Color.RED))
	c.switch_body(0)
	assert(not c.spec.has("guard") and c.choices.has("Helmet"))
	for removed in ["Brigandine","WatchLegs","Sallet"]: assert(not c.parts.has(removed))
	for index in [0,1]:
		c.switch_body(index)
		var found=false
		for button in c.find_children("*","Button",true,false):
			if button.text=="Studded Leather":
				button.pressed.emit()
				found=true
		if not found: push_error("Missing Studded Leather button"); quit(1); return
		for id in ["StuddedHarness","StuddedRidingLegs","StuddedRidingBoots","StuddedTassets"]:
			if not c.parts[id].visible or c.parts[id]!=c.variants[index][id]:
				push_error("Missing "+id); quit(1); return
		print("STUDDED BUTTON PASS ",index)
		for button in c.find_children("*","Button",true,false):
			if button.text=="Brigandine": button.pressed.emit()
		if not c.parts.RivetHelm.visible or not c.parts.RivetCoat.visible or not c.parts.RivetGloves.visible or c.parts.Hands.visible or not c.parts.BrigRidingLegs.visible or not c.parts.BrigRidingBoots.visible or c.parts.StuddedTassets.visible:
			push_error("Brigandine preset failed"); quit(1); return
		c.paint(Color.RED,"Silver rivets")
		assert(c.surfaces["RivetCoat.Pewter"][0].albedo_color.is_equal_approx(Color.RED))
		for style in ["Hair","Auburn","Flaxen","Crop"]:
			c.choose(c.spec.slots.Hair.find(style),"Hair")
			assert(c.parts[style].visible and c.parts[style].mesh != c.loose_hair[style])
			c.choose(0,"Helmet")
			assert(c.parts[style].mesh == c.loose_hair[style])
			c.choose(1,"Helmet")
		print("HELMET HAIR PASS ", index)
		print("BRIGANDINE PASS ",index)
		c.equip("Leather")
		assert(not c.parts.StuddedHarness.visible)
	for i in range(6):
		var action_name = c.pose.get_item_text(i)
		c.play(i,0.0)
		c.player.advance(0.1)
		assert(c.player.current_animation == "Male"+action_name)
		var phase = c.player.current_animation_position/c.player.current_animation_length
		c.player.pause()
		c.body_select.select(0)
		c.switch_body(0)
		assert(not c.player.is_playing() and c.player.assigned_animation==action_name)
		assert(is_equal_approx(phase,c.player.current_animation_position/c.player.current_animation_length))
		c.toggle()
		c.body_select.select(1)
		c.switch_body(1)
		assert(c.player.is_playing() and c.player.current_animation=="Male"+action_name)
		assert(is_equal_approx(phase,c.player.current_animation_position/c.player.current_animation_length))
		assert((c.player.get_animation("Male"+action_name).loop_mode==Animation.LOOP_NONE)==(action_name=="Death"))
	print("MOTION SWITCH PASS")
	for i in range(6):
		c.play(i)
		c.player.advance(.2)
		await process_frame
		var sk=c.parts.Head.get_parent()
		assert(c.player.is_playing())
		print(c.player.current_animation,sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Head")).origin)
	c.equip("Base")
	assert(c.parts.BaseTorso.get_surface_override_material(0).albedo_color.is_equal_approx(Color.RED))
	c.switch_body(0)
	assert(c.parts.BaseTorso.visible and not c.variants[1].BaseTorso.visible)
	print("BODY SWITCH PASS")
	c.back.emit()
	await process_frame
	print("RETURN ",app.screen_id)
	quit()











