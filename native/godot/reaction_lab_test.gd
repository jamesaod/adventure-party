extends SceneTree
func _initialize():call_deferred("run")
func run():
 var lab=load("res://reaction_lab.tscn").instantiate();root.add_child(lab)
 lab.playing=false
 await lab.test_lab()
