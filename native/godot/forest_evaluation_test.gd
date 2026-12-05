extends SceneTree
func _initialize():call_deferred("run")
func run():root.add_child(load("res://forest_evaluation_runner.gd").new())
