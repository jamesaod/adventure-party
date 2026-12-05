extends SceneTree
func _initialize():
 for path in ["res://object_snow.gd","res://outdoor_view.gd","res://combat_hud.gd","res://snow_system.gd","res://object_snow_test.gd"]:
  var source=load(path);assert(source!=null and source.can_instantiate(),path)
 print("OBJECT_SNOW_PARSE_PASS");quit()
