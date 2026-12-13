extends SceneTree
func _initialize():call_deferred("run")
func run():
 var catalog:Dictionary={}
 for unit in JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json")).units:catalog[unit.id]=unit
 preload("res://enemy_policy_test.gd").run(catalog)
 quit()
