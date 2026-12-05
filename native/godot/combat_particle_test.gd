extends SceneTree
var v
func _initialize():call_deferred("run")
func frame_image()->Image:
 for i in 12:await process_frame
 await RenderingServer.frame_post_draw
 return v.camera.get_viewport().get_texture().get_image()
func difference(a:Image,b:Image)->float:
 var sum:=0.
 for y in a.get_height():
  for x in a.get_width():
   var p:=a.get_pixel(x,y);var q:=b.get_pixel(x,y)
   sum+=absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)
 return sum
func texture(color:Color)->ImageTexture:
 var image:=Image.create(1,1,false,Image.FORMAT_RGBAF);image.fill(color);return ImageTexture.create_from_image(image)
func run():
 create_timer(120).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame;app.launch_encounter(true)
 while not app.preview.ready_for_test:await process_frame
 v=app.preview;v.ai.enabled=false
 while not v.outdoor_view.snow_system.ready_field:await process_frame
 v.outdoor_view.snow_system.paused=true;v.outdoor_view.visible=false
 var actor=v.views.values()[0]
 for a in v.views.values():
  a.set_process(false)
  for child in a.find_children("*","GeometryInstance3D",true,false):child.visible=false
 var target:Vector3=actor.global_position+Vector3.UP*.4
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.01;v.camera.far=200.;v.camera.size=1.5;v.camera.global_position=target+Vector3(0,1.5,2);v.camera.look_at(target)
 var id:String=v.views.keys()[0]
 actor.action="idle";v.on_foot_plant(id,actor.global_position);assert(v.snow_kickup.drops.is_empty())
 actor.action="move";v.on_foot_plant(id,actor.global_position);assert(v.snow_kickup.drops.size()==12)
 v.snow_kickup._process(2.);actor.action="idle"
 print("FOOT_CONTACT_INTEGRATION_PASS")
 v.blood.emit_burst(actor,false,{"point":target},Vector3.RIGHT)
 for d in v.blood.bursts[0].drops:d.size*=8.
 v.blood.bursts[0].age=.12;v.blood.set_process(false);v.blood.sync_particles()
 var blood_values:Array=[]
 for hour in [12.,0.]:
  v.lighting.set_meadow_reference(false);v.lighting.set_conditions(hour,0.,"Winter");v.lighting.world.environment.background_color=Color.BLACK
  v.blood.particles.visible=false;var empty:Image=await frame_image()
  v.blood.particles.visible=true;var lit:Image=await frame_image();blood_values.append(difference(lit,empty))
  lit.save_png("user://particle-blood-%d.png"%int(hour))
 print("BLOOD_DIAGNOSTIC ",blood_values," count=",v.blood.particles.multimesh.visible_instance_count," visible=",actor.is_visible_in_tree()," bounds=",v.blood.particles.get_aabb()," camera=",v.camera.global_position)
 assert(blood_values[0]>1. and blood_values[1]<blood_values[0]*.4,"Blood did not darken at night")
 print("BLOOD_LIGHTING_PASS ",blood_values)
 v.blood.particles.visible=false
 var blank:=texture(Color(0,0,0,0));var covered:=texture(Color(1,1,1,0));var eligible:=texture(Color(1,0,1,0));var blocked:=texture(Color(1,0,0,0))
 RenderingServer.global_shader_parameter_set("snow_baseline_trial",false)
 RenderingServer.global_shader_parameter_set("snow_track_bank",blank)
 RenderingServer.global_shader_parameter_set("snow_constraints",eligible)
 RenderingServer.global_shader_parameter_set("ground_snow",covered)
 v.snow_kickup.emit_step(actor.global_position,Vector3.RIGHT)
 for d in v.snow_kickup.drops:d.size*=4.
 v.snow_kickup._process(.12);v.snow_kickup.set_process(false)
 target=actor.global_position+Vector3.UP*.25;v.camera.global_position=target+Vector3(0,1.5,2);v.camera.look_at(target)
 var snow_values:Array=[]
 for hour in [12.,0.]:
  v.lighting.set_conditions(hour,0.,"Winter");v.lighting.world.environment.background_color=Color.BLACK
  v.snow_kickup.particles.visible=false;var empty:Image=await frame_image()
  v.snow_kickup.particles.visible=true;var lit:Image=await frame_image();snow_values.append(difference(lit,empty))
  lit.save_png("user://particle-snow-%d.png"%int(hour))
 assert(snow_values[0]>1. and snow_values[1]<snow_values[0]*.4,"Snow particles did not darken at night")
 print("SNOW_PARTICLE_LIGHTING_PASS ",snow_values)
 v.lighting.set_conditions(12.,0.,"Winter");v.lighting.world.environment.background_color=Color.BLACK
 v.snow_kickup.particles.visible=false;var empty:Image=await frame_image();v.snow_kickup.particles.visible=true
 RenderingServer.global_shader_parameter_set("ground_snow",blank);assert(difference(await frame_image(),empty)<.1,"Bare ground emitted visible snow")
 RenderingServer.global_shader_parameter_set("ground_snow",covered);RenderingServer.global_shader_parameter_set("snow_constraints",blocked);assert(difference(await frame_image(),empty)<.1,"Water/shelter mask emitted visible snow")
 print("SNOW_PARTICLE_LOCAL_MASK_PASS")
 for i in 100:v.snow_kickup.emit_step(actor.global_position,Vector3.RIGHT)
 assert(v.snow_kickup.drops.size()==512);v.snow_kickup._process(2.);assert(v.snow_kickup.drops.is_empty() and not v.snow_kickup.is_processing())
 print("PARTICLE_POOL_EXPIRY_PASS")
 RenderingServer.global_shader_parameter_set("snow_constraints",eligible)
 v.outdoor_view.visible=true
 for a in v.views.values():
  for child in a.find_children("*","GeometryInstance3D",true,false):child.visible=true
 v.camera.size=6.;target=actor.global_position;v.camera.global_position=target+Vector3(0,6,8);v.camera.look_at(target)
 v.snow_kickup.set_process(false)
 var costs:Array=[]
 for active in [false,true]:
  var start:=Time.get_ticks_usec()
  for frame in 240:
   if active:
    if frame%12==0:
     for a in v.views.values():v.snow_kickup.emit_step(a.global_position,Vector3.RIGHT)
    v.snow_kickup._process(1./60.);v.snow_kickup.set_process(false)
   await process_frame
  costs.append((Time.get_ticks_usec()-start)/240000.)
 print("PARTICLE_FRAME_MS off/on ",costs)
 v.snow_kickup.emit_step(actor.global_position,Vector3.RIGHT);v.snow_kickup._process(.08);v.snow_kickup.set_process(false)
 (await frame_image()).save_png("user://particle-gameplay.png")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
