extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():push_error("SNOW_SHADOW_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 snow.paused=true;v.outdoor_view.set_season("Winter");snow.intensity=0.01
 while snow.kernel.shelter_key!="[]":await process_frame
 snow.intensity=0;v.set_process(false)
 snow.command("depth",2)
 while snow.last_stats.get("depth_revision",0)<1:await process_frame
 var tree=v.outdoor_view.get_node("Trees").get_child(0)
 var target:Vector3=tree.global_position+Vector3(0.6,0,0)
 v.camera.size=7;v.camera.position=target+Vector3(0,7,7);v.camera.look_at(target)
 assert(v.lighting.sun.light_angular_distance==0.0)
 var day:Vector3=v.lighting.snow_ambient_irradiance
 assert(day.z>day.y and day.y>day.x,"Snow ambient lost blue tint")
 for size in [2.5,7.0,18.0]:
  v.camera.size=size
  for frame in 50:await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://snow-shadow-fixed-"+str(size)+".png")
 v.lighting.set_meadow_reference(false);v.lighting.set_conditions(0,0,"Winter")
 var night:Vector3=v.lighting.snow_ambient_irradiance
 assert(night.length()<day.length()*0.05,"Snow remains bright at night")
 v.lighting.set_conditions(12,0,"Summer")
 var restored:Vector3=v.lighting.snow_ambient_irradiance
 assert(restored.is_equal_approx(day),"Noon snow lighting did not restore")
 assert(not v.get_viewport().use_taa and v.lighting.world.environment.ssao_enabled)
 print("SNOW_SHADOW_CAPTURE_PASS")
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()
