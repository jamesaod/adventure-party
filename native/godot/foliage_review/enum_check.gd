extends SceneTree
func _initialize():
 for key in ClassDB.class_get_integer_constant_list("Environment"):
  if "SOURCE" in key:print(key)
 quit()
