extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true)
 var v=app.preview
 while not v.ready_for_test:await process_frame
 assert(not v.combat_started and not v.ai.automated())
 var id:String=v.controller.selected_id;var unit:Dictionary=v.controller.selected();var spent:float=unit.spent
 v.end_turn();await v.move_selected(Vector2i(unit.x+1,unit.y))
 assert(v.controller.selected_id==id and unit.spent==spent)
 v.lighting.set_conditions(9.0,0.0)
 var hud=app.screen.get_child(0)
 assert(hud.end_button.text=="SPACE START COMBAT" and not hud.end_button.disabled)
 v.ai.enabled=false
 hud.finish_turn()
 assert(v.combat_started and v.controller.selected_id==id)
 app.show_setup();await process_frame
 print("ENVIRONMENT_START_PASS setup blocks actions; lighting active; button starts without ending turn")
 root.get_node("EvaluationShutdown").shutdown()
