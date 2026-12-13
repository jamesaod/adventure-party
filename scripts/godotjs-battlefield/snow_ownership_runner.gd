extends Node
func _ready():call_deferred("run")
func run():
 get_tree().create_timer(120).timeout.connect(func():push_error("SNOW_OWNERSHIP_TIMEOUT");get_tree().quit(1))
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 var snow=app.preview.outdoor_view.snow_system
 while not snow.ready_field:await get_tree().process_frame
 for i in 10:await get_tree().process_frame
 assert(snow.gpu_field==null)
 assert(snow.gpu_trial.can_sleep())
 assert(snow.last_stats.get("inactive_sleep",false))
 assert(snow.contact_queue.is_empty())
 assert(snow.texture==snow.gpu_trial.gpu.texture)
 snow.command("depth",2.)
 for i in 60:await get_tree().process_frame
 assert(not snow.gpu_trial.can_sleep())
 assert(not snow.last_stats.get("inactive_sleep",true))
 snow.command("melt",0.1)
 for i in 30:await get_tree().process_frame
 assert(not snow.gpu_trial.can_sleep())
 snow.command("clear",0.)
 for i in 30:await get_tree().process_frame
 assert(snow.gpu_trial.can_sleep())
 assert(snow.last_stats.get("inactive_sleep",false))
 snow.intensity=1.
 for i in 30:await get_tree().process_frame
 assert(not snow.gpu_trial.can_sleep())
 print("SNOW_OWNERSHIP_PASS single-owner dry-sleep depth-wake partial-melt clear-sleep snowfall-wake")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
