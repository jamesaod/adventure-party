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
 for zoom in [6.,18.]:
  v.camera.size=zoom;v.camera.position=actor.position+Vector3(0,30,32);v.camera.look_at(actor.position);v.combat_camera.shadow_fit.update(v.camera)
  v.snow_kickup.particles.visible=false
  var empty:=await image_now()
  v.snow_kickup.particles.visible=true
  var snow_image:=await image_now();print("GAMEPLAY_SNOW_PIXELS zoom=",zoom," pixels=",difference(empty,snow_image)," count=",v.snow_kickup.drops.size())
  snow_image.save_png("user://gameplay-snow-"+str(zoom)+".png")
  v.snow_kickup.particles.visible=false
  v.blood.bursts.clear();v.blood.emit_burst(actor,true);v.blood.bursts[0].age=.35;v.blood.set_process(false);v.blood.sync_particles()
  v.blood.particles.visible=false;empty=await image_now();v.blood.particles.visible=true
  var blood_image:=await image_now();print("GAMEPLAY_BLOOD_PIXELS zoom=",zoom," pixels=",difference(empty,blood_image)," count=",v.blood.particles.multimesh.visible_instance_count)
  blood_image.save_png("user://gameplay-blood-"+str(zoom)+".png");v.blood.particles.visible=false
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
