extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(120).timeout.connect(func():quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 v.outdoor_view.set_season("Winter");snow.command("depth",.5);snow.intensity=1.
 await create_timer(2.).timeout
 assert(snow.snowfall_style==2)
 assert(app.find_child("SnowfallAppearance",true,false).item_count==4)
 assert(v.outdoor_view.find_children("PillowSnow*","MeshInstance3D",true,false).is_empty())
 assert(not v.lighting.world.environment.fog_enabled)
 assert(snow.gpu_trial.stats.baseline_inches>=3.)
 assert(snow.flakes.multimesh.visible_instance_count>0)
 print("SNOW_ROLLBACK_PASS")
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
