extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var P=preload("res://projectile_timing.gd")
 var cases=JSON.parse_string(FileAccess.get_file_as_string("res://generated/projectile-fixtures.json"))
 for item in cases:
  var start=Vector3(0,item.start*0.15,0);var end=Vector3(item.distance*0.15,item.end*0.15,0)
  var result=P.plan(start,end,item.speed*0.15)
  if item.expected==null:assert(result.is_empty());continue
  assert(absf(result.seconds-item.expected.seconds)<0.000001)
  assert(absf(result.angle-item.expected.angle)<0.000001)
  assert(P.point(result,0).distance_to(start)<0.00001 and P.point(result,1).distance_to(end)<0.00001)
 var visual=preload("res://projectile_visual.gd")
 var first=visual.create();var second=visual.create()
 assert(first.mesh==second.mesh,"Projectile mesh duplicated")
 assert(absf(first.mesh.get_aabb().end.y)<0.00001,"Arrow tip is not at impact origin")
 assert(first.mesh.surface_get_material(0).albedo_texture!=null)
 first.free();second.free()
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var shooter=view.controller.selected();assert(shooter.combat.get("ranged")!=null)
 var target: Dictionary={}
 for unit in view.controller.state.units:
  if view.controller.can_attack(unit):target=unit;break
 assert(not target.is_empty())
 var socket=view.views[shooter.id].definition.equipment[0].projectileSocket
 assert(socket.schema==1 and socket.position.size()==3)
 var release=view.views[shooter.id].projectile_release_point()
 assert(release.is_finite())
 var forced=RandomNumberGenerator.new()
 for seed_value in 1000:
  forced.seed=seed_value
  if forced.randi_range(1,20)==20:
   view.controller.random.seed=seed_value;break
 var hp=target.hp
 var ammo=shooter.ammo;var shots=shooter.shots_remaining
 await view.attack_selected(target.id)
 assert(shooter.ammo==ammo-1 and shooter.shots_remaining==shots-1)
 assert(not view.controller.busy)
 assert(target.hp<hp and view.views[target.id].embedded_arrows.size()==1,"Successful flight did not apply damage and embed arrow")
 for child in view.get_children():
  if child.has_meta("combat_projectile"):assert(child in view.landed_arrows,"Unowned projectile survived impact")
 print("PROJECTILE_TIMING_GATE_PASS: ",cases.size()," browser fixtures; native bow flight, single ammo/shot debit, cleanup")
 var weak=weakref(view)
 app.show_setup();await process_frame;await process_frame;assert(weak.get_ref()==null);quit()
