extends SceneTree
func _initialize():call_deferred("run")
func run():root.add_child(load("res://window_mode_test_runner.gd").new())
