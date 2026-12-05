extends SceneTree
func _initialize():call_deferred("run")
func run():root.add_child(load("res://workshop_kevin_stall_runner.gd").new())
