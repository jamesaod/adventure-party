extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(90).timeout.connect(func():root.get_node("EvaluationShutdown").shutdown())
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var o=v.outdoor_view
 while not o.snow_system.ready_field:await process_frame
 o.snow_system.paused=true;o.set_season("Winter");o.object_snow.records[0].inches=12.;o.object_snow.refresh()
 v.combat_camera.manual();v.combat_camera.set_process(false);v.camera.near=.05;v.camera.far=150.
 var tree=o.get_node("Trees").get_child(0);var target:Vector3=tree.global_position+Vector3(0,3.,0)
 v.camera.global_position=target+Vector3(0,12,14);v.camera.look_at(target)
 for method in [0,1]:
  o.object_snow.select(method)
  for zoom in [10.,4.]:
   v.camera.size=zoom;await create_timer(.4).timeout;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://object-preview-%d-%d.png"%[method,int(zoom)])
 print("OBJECT_PREVIEW_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
