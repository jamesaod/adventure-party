extends SceneTree
func _initialize():call_deferred("run")
func run():root.add_child(preload("res://workshop_fitting_test_runner.gd").new())
