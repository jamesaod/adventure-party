extends Node
func _ready():call_deferred("run")
func run():
 print("LOG_TEST_START")
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 print("LOG_TEST_APP_READY")
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await get_tree().process_frame
 print("LOG_TEST_ENCOUNTER_READY")
 app.preview.ai.enabled=false
 var hud=app.find_child("CombatFSR",true,false).get_parent()
 while not hud.has_method("show_attack_log"):hud=hud.get_parent()
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 var catalog:Dictionary={}
 for unit in manifest.units:catalog[unit.id]=unit
 print("LOG_TEST_RULES_START")
 preload("res://ranged_test.gd").run(catalog)
 print("LOG_TEST_RULES_DONE")
 hud.show_attack_log();await get_tree().process_frame
 var editor=hud.find_child("AttackLogText",true,false)
 if not (editor is TextEdit and not editor.editable and editor.selecting_enabled):push_error("Log text is not selectable");get_tree().quit(1);return
 var original:=DisplayServer.clipboard_get()
 var box=editor.get_parent()
 for child in box.get_children():
  if child is Button and child.text=="Copy All":child.pressed.emit()
 await get_tree().process_frame
 if DisplayServer.clipboard_get().replace("\r","")!=app.preview.controller.attack_log.text().replace("\r",""):push_error("Copy All mismatch");get_tree().quit(1);return
 DisplayServer.clipboard_set(original)
 print("ATTACK_LOG_PASS: preparation and duplicate impact excluded; counts, saved rolls, selectable text and Copy All")
 get_tree().root.get_node("EvaluationShutdown").shutdown()
