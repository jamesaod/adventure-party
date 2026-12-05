extends SceneTree
func _initialize():call_deferred("run")
func run():
 var catalog:Dictionary={}
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://generated/manifest.json"))
 for d in manifest.units:catalog[d.id]=d
 var start:=Time.get_ticks_msec()
 preload("res://enemy_policy_test.gd").run(catalog)
 print("AI battles elapsed ms: ",Time.get_ticks_msec()-start)
 quit()
