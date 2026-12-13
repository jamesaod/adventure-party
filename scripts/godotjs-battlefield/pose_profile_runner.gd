extends Node
var view
var hud
func _ready():call_deferred("run")
func measure(label:String)->void:
 for i in 180:await get_tree().process_frame
 print("GRASS_CONTACT_PROFILE ",label," ",JSON.stringify(hud.stats_overlay.cpu_details))
func run():
 DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 app.draft.groups=[{"unit_id":"wood-elf-archer","team":"friendly","count":6},{"unit_id":"orc-warrior","team":"hostile","count":18}]
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 view=app.preview;view.ai.enabled=false
 hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 hud.set_process_input(false);view.set_process_input(false);view.set_process_unhandled_input(false);get_tree().root.gui_disable_input=true
 hud.stats_overlay.set_held(true)
 await measure("pose_optimized")
 print("POSE_PROFILE_PASS")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
