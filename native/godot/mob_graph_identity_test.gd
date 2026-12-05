extends SceneTree
func _initialize():call_deferred("run")
func run():root.add_child(load("res://mob_graph_identity_runner.gd").new())
