extends SceneTree
var v
func _initialize():call_deferred("run")
func image_now()->Image:
 for i in 16:await process_frame
 await RenderingServer.frame_post_draw
 return v.camera.get_viewport().get_texture().get_image()
func difference(a:Image,b:Image)->int:
 var n:=0
 for y in a.get_height():
  for x in a.get_width():
   var p:=a.get_pixel(x,y);var q:=b.get_pixel(x,y)
   if absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)>.06:n+=1
 return n
func run():
 create_timer(100).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame;app.launch_encounter(true)
 while not app.preview.ready_for_test:await process_frame
 v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");snow.command("depth",2.);await create_timer(.8).timeout
 var actor=v.views.values()[0];actor.position=Vector3(-5,0,2);actor.paused=false;actor.set_action("move")
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.size=10.;v.camera.position=Vector3(-5,30,34);v.camera.look_at(Vector3(-9,0,0));v.combat_camera.shadow_fit.update(v.camera)
 var peak:=0
 for i in 100:
  actor.position.x+=.01
  await process_frame
  peak=maxi(peak,v.snow_kickup.drops.size())
 assert(peak>0,"Walking never emitted snow");print("REAL_WALK_PARTICLES ",peak)
 actor.set_process(false);v.snow_kickup.set_process(false)
 for a in v.views.values():a.set_process(false)
 v.outdoor_view.set_process(false)
 snow.paused=true
 RenderingServer.global_shader_parameter_set("weather_wind",0.)
 for node in v.find_children("*","Node",true,false):node.set_process(false);node.set_physics_process(false)
 var foot:Dictionary=actor.snow_contacts().back()
 v.snow_kickup.emit_step(Vector3(foot.x,0,foot.z),Vector3.RIGHT);v.snow_kickup._process(.3);v.snow_kickup.set_process(false)
 v.lighting.set_meadow_reference(false)
 for hour in [12.,0.]:
  v.lighting.set_conditions(hour,0.,"Winter")
  for zoom in [6.,12.]:
   v.camera.size=zoom;v.camera.position=actor.position+Vector3(0,30,32);v.camera.look_at(actor.position);v.combat_camera.shadow_fit.update(v.camera)
   v.snow_kickup.particles.visible=false
   v.blood.bursts.clear()
   var bone:int=-1
   for i in actor.skeleton.get_bone_count():
    if "spine" in actor.skeleton.get_bone_name(i).to_lower():bone=i;break
   var wound:Vector3=(actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(bone)).origin
   v.blood.emit_burst(actor,false,{"point":wound,"bone":bone},Vector3.RIGHT)
   v.blood.set_process(false)
   for age in [.08,.18,.30]:
    v.blood.bursts[0].age=age;v.blood.sync_particles()
    assert(v.blood.particles.multimesh.visible_instance_count>0)
    (await image_now()).save_png("user://splash-%d-%d-%.2f.png"%[hour,zoom,age])
   print("SPLASH_CAPTURE hour=",hour," zoom=",zoom)
 v.lighting.set_conditions(12.,0.,"Winter");v.camera.size=6.
 v.blood.bursts.clear();v.begin_death(actor);actor.paused=true
 for i in 12:
  actor.clock+=.1;actor.sample();v.blood._process(.1);v.blood.set_process(false)
  if i in [2,6,10]:(await image_now()).save_png("user://splash-fall-%d.png"%i)
 print("SPLASH_FALL_CAPTURE_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
