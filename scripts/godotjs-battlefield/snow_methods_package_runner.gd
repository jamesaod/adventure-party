extends Node
func _ready():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();add_child(app)
 for cycle in 2:
  app.launch_encounter(true);app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await get_tree().process_frame
  var v=app.preview;v.ai.enabled=false
  while not is_instance_valid(v.outdoor_view.snow_methods):await get_tree().process_frame
  var f=v.outdoor_view.snow_methods
  while f.busy:await get_tree().process_frame
  for i in 4:
   f.select(i);await get_tree().create_timer(.12).timeout
   assert(f.views[i].visible)
  if cycle==0:
   f.select(0);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("user://four-snow-packaged.png")
  app.show_setup();await get_tree().process_frame;await get_tree().process_frame
 print("SNOW_METHODS_PACKAGED_TRANSITIONS_PASS")
 get_node("/root/EvaluationShutdown").shutdown()
