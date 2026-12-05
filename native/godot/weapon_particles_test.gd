extends SceneTree
var v
var captures:=0
var hour:=12.
func _initialize():call_deferred("run")
func capture_impact(kind:String,_id:String,data:Dictionary):
 if kind!="impact" or data.outcome.get("damage",0)<=0:return
 assert(not data.ranged,"Fixture did not exercise melee")
 await create_timer(.28).timeout
 assert(v.blood.particles.multimesh.visible_instance_count>=16,"Missing visible droplets")
 await RenderingServer.frame_post_draw
 v.camera.get_viewport().get_texture().get_image().save_png("user://weapon-blood-%d.png"%hour)
 captures+=1
func run():
 create_timer(100).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.draft.groups[0].unit_id="orc-warrior"
 app.launch_encounter(true)
 while not app.preview.ready_for_test:await process_frame
 v=app.preview;v.ai.enabled=false;v.start_combat()
 while not v.outdoor_view.snow_system.ready_field:await process_frame
 v.outdoor_view.snow_system.paused=true
 var source=v.controller.state.units.filter(func(u):return u.team=="friendly")[0]
 var victim=v.controller.state.units.filter(func(u):return u.team=="hostile")[0]
 v.controller.field={"radius":12,"blocked":[],"edges":[],"depths":{}}
 for unit in v.controller.state.units:unit.x=6;unit.y=unit.deployment_index+3
 source.x=0;source.y=0;victim.x=1;victim.y=0;victim.hp=1000
 source.attacks_remaining=4;v.controller.selected_id=source.id
 for unit in v.controller.state.units:v.views[unit.id].position=v.grounded_position(preload("res://movement_rules.gd").world(Vector2i(unit.x,unit.y)))
 var actor=v.views[source.id];var target=v.views[victim.id]
 await v.turn_toward(actor,target.position)
 actor.set_action(actor.attack_slot());actor.clock=.1;actor.sample()
 var signature=actor.pose_signature()
 var assignment=actor.definition.assignments[actor.attack_slot()]
 var timing=preload("res://combat_timing.gd").attack(assignment,actor.attack_slot())
 var contact=preload("res://melee_contact.gd").plan(actor,target,timing.duration,timing.windup)
 assert(not contact.hit.is_empty() and contact.direction.length()>.99)
 assert(actor.clock==.1 and actor.pose_signature()==signature,"Planning changed the visible pose")
 assert(contact.time>0 and contact.time<timing.duration)
 print("WEAPON_CONTACT ",contact)
 var warm=preload("res://melee_contact.gd").plan(actor,target,timing.duration,timing.windup)
 assert(warm.direction.distance_to(contact.direction)<.0001 and absf(warm.time-contact.time)<.0001)
 print("WEAPON_WARM_MS ",warm.sample_ms)
 var old_actor:Transform3D=actor.global_transform;var old_target:Transform3D=target.global_transform
 var rotation:=Transform3D(Basis(Vector3.UP,1.2),Vector3(2,0,-3))
 actor.global_transform=rotation*old_actor;target.global_transform=rotation*old_target
 actor.sample();target.sample()
 var rotated=preload("res://melee_contact.gd").plan(actor,target,timing.duration,timing.windup)
 assert(rotated.direction.distance_to(rotation.basis*contact.direction)<.001,"Direction used fixed world/victim facing")
 assert(absf(rotated.time-contact.time)<.001)
 actor.global_transform=old_actor;target.global_transform=old_target;actor.sample();target.sample()
 actor.set_action("idle")
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.size=6.
 v.camera.position=(actor.position+target.position)*.5+Vector3(0,30,32);v.camera.look_at((actor.position+target.position)*.5);v.combat_camera.shadow_fit.update(v.camera)
 v.lighting.set_meadow_reference(false)
 v.combat_event.connect(capture_impact)
 var rng=RandomNumberGenerator.new();var chosen:=0
 for seed_value in 1000:
  rng.seed=seed_value
  if rng.randi_range(1,20)==19:chosen=seed_value;break
 for h in [12.,0.]:
  hour=h;v.lighting.set_conditions(hour,0.,"Winter")
  v.controller.random.seed=chosen
  var hp=victim.hp
  await v.attack_selected(victim.id)
  assert(victim.hp<hp)
 assert(captures==2,"Production melee captures did not complete")
 print("WEAPON_PARTICLES_PASS: saved orc animation, restored pose, actual melee hit timing, daylight/moonlight droplets")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
