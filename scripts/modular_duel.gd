extends SceneTree
const Config=preload("res://encounter_config.gd")
const Rules=preload("res://movement_rules.gd")
var testing=false
var d
func _initialize():go.call_deferred()
func go():
	testing=OS.get_cmdline_user_args().has("test")
	d=OS.get_cmdline_user_args()[-1]
	if testing:create_timer(70).timeout.connect(func():quit(2))
	var app=load("res://app.tscn").instantiate()
	root.add_child(app)
	current_scene=app
	await process_frame
	app.show_character_creator()
	await process_frame
	var c=app.screen.get_child(-1)
	var austrian=OS.get_cmdline_user_args().has("--austrian")
	c.switch_body(1 if austrian else 0)
	c.equip("Brigandine" if austrian else "Sylvan")
	if austrian:
		c.choose(0,"Helmet")
		c.pick_face(3)
		c.select_cut(14)
	var profile=c.character_profile()
	if not c.apply_character_profile(profile):quit(3);return
	c.reparent(root)
	c.hide()
	c.play(0,0)
	await process_frame
	var config=Config.defaults()
	config.groups[0]={"unit_id":"rowan-fighter","team":"friendly","count":1}
	config.groups[1].count=1
	config.combat_seed=418
	app.launch_encounter(true,config,{},{"unit-0000":c})
	var v=app.preview
	v.tree_exiting.connect(c.queue_free)
	v.ai_enabled=false
	while not v.ready_for_test:await process_frame
	v.ai.enabled=false
	var u=v.controller.state.units[0]
	var foe=v.controller.state.units[1]
	var a=v.views[u.id]
	var adapter=a.get_node_or_null("CharacterAdapter")
	if not adapter:
		print("MOUNT FAILED ",a.skeleton.get_bone_count()," ",c.parts.Gathered.get_parent().get_bone_count())
		quit(4)
		return
	v.combat_camera.manual()
	v.combat_camera.set_process(false)
	u.x=-1;u.y=0;foe.x=1;foe.y=0
	if not testing:
		foe.hp=36
		foe.max_hp=36
	v.controller.selected_id=u.id
	for unit in [u,foe]:
		var pawn=v.views[unit.id]
		pawn.position=v.grounded_position(Rules.world(Vector2i(unit.x,unit.y)))
		pawn.rotation.y=PI/2 if unit==u else -PI/2
	var center=v.grounded_position(Vector3(.45,0,0))+Vector3.UP*.42
	v.camera.position=center+Vector3(.15,.43,1).normalized()*44
	v.camera.look_at(center)
	v.camera.size=2.65
	v.start_combat()
	v.camera.position=center+Vector3(.15,.43,1).normalized()*44
	v.camera.look_at(center)
	await create_timer(.45).timeout
	print("MOUNTED ",adapter.pairs.size()," ",a.equipment.keys()," ",c.gear.Torso)
	if austrian:
		if c.current!=7 or c.cut!=14 or not c.parts.RivetCoat.is_visible_in_tree():quit(7);return
		for part in [c.fitted_head,c.locks]:
			var copy=c.combat_preview.copies.get(part)
			if not is_instance_valid(copy) or not copy.is_visible_in_tree() or not a.is_ancestor_of(copy):quit(8);return
	if testing:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(d+"/DuelStart.png")
	if not v.controller.legal_moves().has(Rules.key(Vector2i.ZERO)):
		print("Move unavailable ",v.controller.legal_moves().keys())
		quit(5)
		return
	await v.move_selected(Vector2i.ZERO)
	while v.controller.busy:await process_frame
	center=(a.position+v.views[foe.id].position)*.5+Vector3.UP*.4
	v.camera.position=center+Vector3(-.24,.47,1).normalized()*44
	v.camera.look_at(center)
	v.camera.size=2.25
	v.orbit_pivot=center
	print("MOVED ",u.x," ",u.y," attack ",v.controller.can_attack(foe))
	if not testing:
		v.combat_camera.manual()
		v.combat_camera.set_process(true)
		v.ai.enabled=true
		v.ai_enabled=true
		v.refresh()
		return
	if not v.controller.can_attack(foe):quit(6);return
	var hp=foe.hp
	var rng=RandomNumberGenerator.new()
	for n in 1000:
		rng.seed=n
		if rng.randi_range(1,20)==19:v.controller.random.seed=n;break
	v.attack_selected(foe.id)
	var captured=false
	while v.controller.busy:
		await process_frame
		if not captured and a.action==a.attack_slot() and a.clock>.42:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(d+"/DuelHit.png")
			captured=true
	print("DUEL ",hp," -> ",foe.hp," frames ",adapter.samples," captured ",captured)
	quit(int(not captured or foe.hp>=hp))
