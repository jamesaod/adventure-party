extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(150).timeout.connect(func():push_error("CONTOUR_VISUAL_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.combat_camera.manual()
 var C=preload("res://terrain_contours.gd");var F=preload("res://outdoor_field.gd")
 assert(C.enabled)
 for actor in view.views.values():assert(absf(actor.position.y-F.elevation(actor.position.x,actor.position.z))<.001)
 for tree in view.outdoor_view.get_node("Trees").get_children():assert(absf(tree.position.y-F.elevation(tree.position.x,tree.position.z))<.001)
 var grass=view.outdoor_view.get_node("Grass").get_children()[0].multimesh
 assert(grass.instance_count>0)
 view.camera.size=24.;view.camera.position=Vector3(12,15,18);view.camera.look_at(Vector3.ZERO)
 var check:=Vector3(-10,F.elevation(-10,0),0)
 var picked:Vector3=view.terrain_pointer_hit(view.camera.unproject_position(check))
 assert(picked.distance_to(check)<.01)
 await create_timer(2.).timeout;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("user://gentle-terrain-trial.png")
 print("TERRAIN_CONTOURS_VISUAL_PASS");quit()
