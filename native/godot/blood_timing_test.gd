extends SceneTree
var v
var captures:=0
var mode:=""
var hour:=12.
var zoom:=12.
func _initialize():call_deferred("run")
func impact(kind:String,_id:String,data:Dictionary):
 if kind!="impact" or data.outcome.get("damage",0)<=0:return
 var start:=Time.get_ticks_usec()
 var frame:=Engine.get_process_frames()
 assert(v.blood.particles.multimesh.visible_instance_count>=32,"Impact frame lacks blood")
 assert(v.blood.bursts[-1].age==0.,"Blood was delayed after impact")
 print("BLOOD_IMPACT_FRAME ",mode," hour=",hour," frame=",frame," particles=",v.blood.particles.multimesh.visible_instance_count)
 await RenderingServer.frame_post_draw
 print("BLOOD_FIRST_RENDER_MS ",(Time.get_ticks_usec()-start)/1000.)
 captures+=1
func run():
 create_timer(150).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 for unit_id in ["orc-warrior","wood-elf-archer"]:
  mode=unit_id
  app.draft.groups[0].unit_id=unit_id;app.launch_encounter(true)
  while not app.preview.ready_for_test:await process_frame
  v=app.preview;v.ai.enabled=false;v.start_combat()
  while not v.outdoor_view.snow_system.ready_field:await process_frame
  v.outdoor_view.snow_system.paused=true
  RenderingServer.global_shader_parameter_set("weather_wind",0.)
  var source=v.controller.state.units.filter(func(u):return u.team=="friendly")[0]
  var victim=v.controller.state.units.filter(func(u):return u.team=="hostile")[0]
  v.controller.field={"radius":20,"blocked":[],"edges":[],"depths":{}}
  for unit in v.controller.state.units:unit.x=8;unit.y=unit.deployment_index+3
  source.x=-4;source.y=0;victim.x=-3 if unit_id=="orc-warrior" else -1;victim.y=0;victim.hp=1000
  source.attacks_remaining=100;source.shots_remaining=100;v.controller.selected_id=source.id
  for unit in v.controller.state.units:v.views[unit.id].position=v.grounded_position(preload("res://movement_rules.gd").world(Vector2i(unit.x,unit.y)))
  var target=v.views[victim.id]
  v.combat_camera.manual();v.combat_camera.set_process(false);v.combat_camera.enabled=false
  v.camera.size=zoom;v.camera.position=target.position+Vector3(0,30,32);v.camera.look_at(target.position);v.combat_camera.shadow_fit.update(v.camera)
  v.lighting.set_meadow_reference(false)
  v.combat_event.connect(impact)
  var rng=RandomNumberGenerator.new();var chosen:=0
  for seed_value in 1000:
   rng.seed=seed_value
   if rng.randi_range(1,20)==19:chosen=seed_value;break
  for h in [12.,0.]:
   hour=h;v.lighting.set_conditions(hour,0.,"Winter");v.controller.random.seed=chosen
   var before:=captures
   await v.attack_selected(victim.id)
   while captures==before:await process_frame
  app.show_setup();await process_frame;await process_frame
 assert(captures==4)
 print("BLOOD_LIVE_TIMING_PASS: 4 real melee/arrow impacts, immediate first burst, no process pause or hidden particles")
 root.get_node("EvaluationShutdown").shutdown()
