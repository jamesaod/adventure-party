extends SceneTree
var v
var captures:=0
var mode:=""
var hour:=12.
var zoom:=12.
var scores:Array=[]
func _initialize():call_deferred("run")
func image_now()->Image:
 for i in 20:await process_frame
 await RenderingServer.frame_post_draw
 return v.camera.get_viewport().get_texture().get_image()
func impact(kind:String,_id:String,data:Dictionary):
 if kind!="impact" or data.outcome.get("damage",0)<=0:return
 await create_timer(.18).timeout
 var prior=v.process_mode;v.process_mode=Node.PROCESS_MODE_DISABLED
 var blood=v.blood
 print("RENDER_IMPACT ",mode," ranged=",data.ranged," bursts=",blood.bursts.size()," count=",blood.particles.multimesh.visible_instance_count)
 blood.particles.visible=false;var off=await image_now()
 blood.particles.visible=true;var on=await image_now()
 blood.particles.visible=false;var control=await image_now()
 blood.particles.visible=true
 var mask:Dictionary={}
 for b in blood.bursts:
  for d in b.drops:
   var center:Vector2i=Vector2i(v.camera.unproject_position(blood.drop_position(b,d)))
   for yy in range(maxi(0,center.y-10),mini(on.get_height(),center.y+11)):
    for xx in range(maxi(0,center.x-10),mini(on.get_width(),center.x+11)):mask[Vector2i(xx,yy)]=true
 var count:=0;var energy:=0.
 for pixel in mask:
  var a:Color=on.get_pixelv(pixel);var b:Color=off.get_pixelv(pixel);var c:Color=control.get_pixelv(pixel)
  var red:float=(a.r-b.r)-.5*((a.g-b.g)+(a.b-b.b))
  var noise:float=absf((c.r-b.r)-.5*((c.g-b.g)+(c.b-b.b)))
  if a.r>a.g*1.3 and red>noise+(.018 if hour==12. else .003):count+=1;energy+=red
 on.save_png("user://blood-render-%s-%d-%d.png"%[mode,hour,zoom])
 off.save_png("user://blood-off-%s-%d-%d.png"%[mode,hour,zoom])
 scores.append({"mode":mode,"hour":hour,"zoom":zoom,"pixels":count,"energy":energy})
 print("BLOOD_RENDER_PIXELS ",scores[-1])
 v.process_mode=prior;captures+=1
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
 print("BLOOD_RENDER_RESULTS ",scores)
 assert(scores.size()==4)
 for score in scores:assert(score.pixels>=40,"No reliably visible blood pixels")
 print("BLOOD_RENDER_PASS")
 root.get_node("EvaluationShutdown").shutdown()
