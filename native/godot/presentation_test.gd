extends SceneTree
func _initialize()->void:call_deferred("run")
func count_blue(image:Image)->int:
 var count:=0
 for y in image.get_height():
  for x in image.get_width():
   var c:=image.get_pixel(x,y)
   if c.b>0.65 and c.b>c.r*1.2 and c.g>c.r*1.2:count+=1
 return count
func run()->void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.draft.map_id="validation-field"
 app.draft.groups=[{"unit_id":"orc-warrior-flail","team":"friendly","count":2},{"unit_id":"orc-warrior","team":"hostile","count":1}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var wheel:=InputEventMouseButton.new();wheel.pressed=true;wheel.button_index=MOUSE_BUTTON_WHEEL_UP
 for i in 100:view._unhandled_input(wheel)
 assert(is_equal_approx(view.camera.size,2.0),"Closer zoom limit not reached")
 wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
 for i in 100:view._unhandled_input(wheel)
 assert(is_equal_approx(view.camera.size,view.combat_camera.maximum_zoom_size(view.camera)),"Zoom-out limit changed")
 var unit=view.controller.state.units[0];var actor=view.views[unit.id];var other=view.views[view.controller.state.units[1].id]
 assert(actor.flails.size()==1)
 actor.paused=true;other.paused=true;other.set_action("move",0.5)
 var signature=other.pose_signature();var other_time=other.clock
 var flail=actor.flails[0];var handle=flail.visual.global_transform
 var fit=actor.equipment.main.fit
 actor.set_action("one-handed-swing",0.4)
 assert(flail.head.global_position.is_finite())
 actor.ground_sampler=func(x:float,z:float)->float:return 0.2*x-0.1*z
 unit.alive=false;view.begin_death(actor)
 actor.clock=100;actor.sample()
 assert(other.pose_signature()==signature and other.clock==other_time)
 assert(actor.equipment.main.fit==fit,"Handle detached")
 assert(actor.global_basis.y.normalized().dot(Vector3(-0.2,1,0.1).normalized())>0.9999)
 var clearance:=INF
 for support in actor.get_meta("death_support"):
  var point:Vector3=actor.global_transform*support+Vector3.UP*actor.death_lift
  clearance=minf(clearance,point.y-actor.ground_sampler.call(point.x,point.z))
 assert(absf(clearance)<0.0001,"Corpse ground support missed slope")
 assert(actor.settled_death)
 var settled_clock:float=actor.clock;actor.paused=false;actor._process(0.2);actor.paused=true
 assert(actor.clock==settled_clock,"Settled corpse kept resampling")
 var points:PackedVector3Array=flail.chain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 assert(points.size()==480)
 for point in points:assert(point.is_finite())
 var stable=points.duplicate();actor.sample();assert(flail.chain.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==stable)
 assert(view.blood.bursts.size()==1 and view.blood.bursts[0].drops.size() in [32,36,40,44,48])
 for i in 20:view.blood.emit_burst(actor,false)
 assert(view.blood.bursts.size()<=16)
 view.blood._process(20);assert(view.blood.bursts.is_empty() and not view.blood.is_processing())
 # Independent pose / visibility authority reused by outline proxies.
 var skinned:=0
 for record in view.outlines.proxies:
  var source=record.source.get_ref()
  assert(record.proxy.mesh==source.mesh)
  if source.skin!=null:
   skinned+=1;assert(record.proxy.skin==source.skin)
   assert(record.proxy.get_node(record.proxy.skeleton)==source.get_node(source.skeleton))
 assert(skinned>0)
 # Isolate a living friendly in the camera and place opaque cover in front.
 var target:Vector3=other.position+Vector3.UP*0.5
 view.camera.position=target+Vector3(0,3,4);view.camera.look_at(target);view.camera.size=4
 var box:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(1.6,2,0.15);box.mesh=mesh;view.add_child(box)
 box.position=other.position+Vector3(0,0.7,0.7)
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(0.3,0.3,0.3);box.material_override=mat
 preload("res://unit_outlines.gd").register_cover(box)
 for i in 12:await process_frame
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  var mask=view.outlines.viewport.get_texture().get_image();mask.save_png("user://g052-mask.png")
  var picture=view.get_viewport().get_texture().get_image();picture.save_png("user://g052-outlines.png")
  var blue:=count_blue(picture)
  print("OUTLINE_BLUE_PIXELS ",blue)
  assert(blue>40,"Occluded friendly outline absent")
  box.get_node("OutlineCover").hide()
  for i in 6:await process_frame
  await RenderingServer.frame_post_draw
  var non_cover_blue:=count_blue(view.get_viewport().get_texture().get_image())
  assert(non_cover_blue<blue/2,"Non-cover geometry triggered faction outline")
  box.hide()
  for i in 6:await process_frame
  await RenderingServer.frame_post_draw
  var clear_image=view.get_viewport().get_texture().get_image()
  var clear_blue:=count_blue(clear_image)
  print("VISIBLE_BLUE_PIXELS ",clear_blue)
  assert(clear_blue<blue/2,"Visible body was treated as occluded")
  clear_image.save_png("user://g052-visible.png")
 # Exercise the imported flail action through normal combat resolution.
 var attacker=view.controller.state.units[1];var enemy=view.controller.state.units[2]
 view.controller.selected_id=attacker.id;attacker.x=0;attacker.y=0;enemy.x=1;enemy.y=0;enemy.hp=1000;enemy.max_hp=1000
 other.position=Vector3.ZERO;view.views[enemy.id].position=preload("res://movement_rules.gd").world(Vector2i(1,0));other.paused=false
 assert(other.attack_slot()=="flail")
 var rng:=RandomNumberGenerator.new()
 for seed_value in 1000:
  rng.seed=seed_value
  if rng.randi_range(1,20)==20:view.controller.random.seed=seed_value;break
 await view.attack_selected(enemy.id)
 assert(enemy.hp<1000 and not view.controller.busy)
 assert(actor.action=="death" and actor.settled_death)
 var weak=weakref(view);app.show_setup();await process_frame;await process_frame;assert(weak.get_ref()==null)
 print("PRESENTATION_GATE_PASS: flail fit/bake/flexible chain; independent animation; bounded blood/expiry; shared outline skin/meshes; GPU occlusion; teardown")
 quit()

