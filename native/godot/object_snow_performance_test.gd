extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var o=v.outdoor_view
 while not o.snow_system.ready_field:await process_frame
 o.snow_system.paused=true;o.set_season("Winter")
 var start:=Time.get_ticks_usec();o.snow_system.command("depth",2.);print("OBJECT_SNOW_COLD_DEPTH_MS ",(Time.get_ticks_usec()-start)/1000.)
 start=Time.get_ticks_usec();o.object_snow.select(1);print("OBJECT_SNOW_COLD_SWITCH_MS ",(Time.get_ticks_usec()-start)/1000.)
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.05;v.camera.far=250.;v.camera.global_position=Vector3(0,70,80);v.camera.look_at(Vector3.ZERO)
 for zoom in [30.,80.]:
  v.camera.size=zoom
  for mode in [-1,0,1]:
   if mode>=0:o.object_snow.select(mode)
   for record in o.object_snow.records.values():record.mesh.visible=mode>=0
   await create_timer(.5).timeout
   var times:Array=[]
   for i in 120:
    start=Time.get_ticks_usec();await process_frame;times.append((Time.get_ticks_usec()-start)/1000.)
   times.sort();print("OBJECT_SNOW_WIDE_MS zoom=",zoom," mode=",mode," median=",times[60]," p95=",times[114])
 print("OBJECT_SNOW_WIDE_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
