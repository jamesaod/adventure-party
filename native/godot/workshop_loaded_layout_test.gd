extends SceneTree
func _initialize():call_deferred("run")
func run():
 var editor=preload("res://mob_workshop.gd").new();root.add_child(editor)
 while editor.client.busy:await process_frame
 editor.client.library=ProjectSettings.globalize_path("user://workshop-loaded-layout-"+str(Time.get_ticks_usec()))
 var opened:Dictionary=await editor.service_request({"op":"open","id":"wood-elf-archer"});editor.accept(opened);await editor.perform("preview")
 for size in [Vector2i(1600,1000),Vector2i(900,800)]:
  root.size=size
  for stage in 6:
   editor.show_stage(stage);editor.page_scroll.scroll_vertical=0
   await process_frame;await process_frame;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("user://workshop-loaded-%d-%d.png"%[size.x,stage])
   if not is_instance_valid(editor.actor):push_error("Stage discarded loaded actor");quit(1);return
 while editor.hand_client.busy or editor.quiver_client.busy or editor.model_gallery.rendering:await process_frame
 editor.free();print("PASS loaded actor survives all six stages at wide and narrow sizes; screenshots captured");quit()
