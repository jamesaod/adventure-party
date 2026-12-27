extends Node
var view
var rows:Array=[]
var fixed_camera:Transform3D
var fixed_size:=20.0
func _ready():call_deferred("run")
func frame():
 if is_instance_valid(view):
  view.camera.transform=fixed_camera;view.camera.size=fixed_size
 await get_tree().process_frame
 await RenderingServer.frame_post_draw
func sample(stage:String)->void:
 for i in 45:await frame()
 var times:Array=[];var gpu:Array=[]
 var previous=Time.get_ticks_usec()
 for i in 120:
  await frame()
  var now=Time.get_ticks_usec();times.append((now-previous)/1000.);previous=now
  gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport().get_viewport_rid()))
 times.sort();gpu.sort()
 var row={"stage":stage,"median_ms":times[times.size()/2],"p95_ms":times[int(times.size()*.95)],"gpu_ms":gpu[gpu.size()/2]}
 rows.append(row);print("SHAFT_PROFILE ",JSON.stringify(row))
func run():
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false
 view.combat_camera.manual();view.combat_camera.set_process(false);view.set_process_unhandled_input(false)
 fixed_camera=view.camera.transform;fixed_size=view.camera.size
 RenderingServer.viewport_set_measure_render_time(view.get_viewport().get_viewport_rid(),true)
 var light=view.lighting;var clouds=light.cloud_shadows;var shafts=clouds.shafts
 assert(not shafts.active and shafts.strength==0.)
 app.find_child("DaylightClouds",true,false).value=50.
 app.find_child("WeatherWIND",true,false).value=0.
 for i in 120:await frame()
 light.set_conditions(15.,.5);light.cloud_sharpness=.8
 for i in 30:await frame()
 var original:Environment=light.world.environment
 var fog_energy:float=light.sun.light_volumetric_fog_energy
 var sun_energy:float=light.sun.light_energy
 var bakes:int=clouds.bake_count
 var control=app.find_child("CloudLightShafts",true,false)
 assert(control!=null)
 await sample("off")
 view.get_viewport().get_texture().get_image().save_png("user://cloud-shafts-off.png")
 control.value=65.
 await sample("on_65")
 assert(shafts.active and shafts.volume.visible)
 assert(light.world.environment.volumetric_fog_enabled)
 assert(is_equal_approx(light.sun.light_energy,sun_energy))
 assert(clouds.bake_count==bakes,"Shafts must reuse cached cloud mask")
 view.get_viewport().get_texture().get_image().save_png("user://cloud-shafts-on.png")
 control.value=0.
 await sample("off_restored")
 assert(light.world.environment==original and not shafts.active)
 assert(light.sun.light_volumetric_fog_energy==fog_energy)
 control.value=65.;await frame()
 app.find_child("DaylightClouds",true,false).value=0.
 for i in 3:await frame()
 assert(not shafts.active)
 app.find_child("DaylightClouds",true,false).value=50.
 for i in 15:await frame()
 assert(shafts.active)
 light.set_meadow_reference(true)
 for i in 3:await frame()
 assert(not shafts.active and light.world.environment==light.lab_environment)
 light.set_meadow_reference(false)
 for i in 3:await frame()
 assert(shafts.active)
 light.set_conditions(0.,.5)
 for i in 3:await frame()
 assert(not shafts.active,"No sunlight shafts at night")
 control.value=0.
 var f=FileAccess.open("user://cloud-shafts-profile.json",FileAccess.WRITE);f.store_string(JSON.stringify(rows,"  "));f.close()
 print("CLOUD_SHAFTS_PASS opt-in, real slider, shared mask cache, unchanged sun, restore, clear sky and night")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
