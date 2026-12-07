extends Node
func _ready():call_deferred("run")
func run():
 get_tree().create_timer(150).timeout.connect(func():push_error("TERRAIN_PACKAGE_TIMEOUT");get_tree().quit(2))
 var C=preload("res://terrain_contours.gd")
 if not C.enabled or not ProjectSettings.get_setting("terrain_trial/gentle_contours",false):push_error("Trial not enabled in package");get_tree().quit(1);return
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var F=preload("res://outdoor_field.gd");var view=app.preview;view.ai.enabled=false
 for actor in view.views.values():
  if absf(actor.position.y-F.elevation(actor.position.x,actor.position.z))>.001:push_error("Actor grounding mismatch");get_tree().quit(1);return
 var largest:float=0.
 for x in range(-20,21):largest=maxf(largest,C.lift(x,0))
 if largest<.1:push_error("Missing bank contours");get_tree().quit(1);return
 await RenderingServer.frame_post_draw
 print("TERRAIN_PACKAGE_PASS enabled=true max_lift=",largest)
 app.show_setup();await get_tree().process_frame;await get_tree().process_frame
 get_tree().root.get_node("EvaluationShutdown").shutdown()
