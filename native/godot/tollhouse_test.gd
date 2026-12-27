extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate()
 root.add_child(app)
 await process_frame
 app.show_exploration()
 var walk=app.screen.get_node("Walk")
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://tollhouse-check.png")
 for action in ["forward","forward","forward","forward","door","forward","forward","door","forward","forward"]:
  walk.command(action)
  if walk.motion.is_running():await walk.motion.finished
 if walk.cell!=Vector2i(3,6) or walk.steps!=7:push_error("route failed");quit(1);return
 walk.command("restart")
 if walk.steps or walk.opened.size():push_error("reset failed");quit(1);return
 walk.command("exit")
 await process_frame
 print("TOLLHOUSE_PASS")
 root.get_node("EvaluationShutdown").shutdown()

