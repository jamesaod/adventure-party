extends Node
func _ready():call_deferred("run")
func run():
 get_tree().create_timer(120).timeout.connect(func():push_error("BUSY_QUIT_TIMEOUT");get_tree().quit(2))
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var snow=app.preview.outdoor_view.snow_system
 if OS.get_cmdline_user_args().has("--snow-cold-start"):
  await get_tree().create_timer(0.5).timeout
 else:
  while not snow.ready_field:await get_tree().process_frame
  app.find_child("WeatherSNOW",true,false).value=100
  while not snow.busy:await get_tree().process_frame
 print("BUSY_QUIT_REQUEST ready=",snow.ready_field," busy=",snow.busy)
 get_tree().root.get_node("EvaluationShutdown").shutdown()
