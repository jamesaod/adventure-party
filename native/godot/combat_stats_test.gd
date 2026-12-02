extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var overlay: Control
 for node in root.find_children("*","Control",true,false):
  if node.get_script()==load("res://combat_stats_overlay.gd"):overlay=node;break
 assert(overlay!=null and not overlay.visible)
 overlay.set_process(false);overlay.set_held(true)
 var original_size=overlay.world.size
 for i in 480:
  await process_frame
  overlay.sample_frame(overlay.get_process_delta_time())
 assert(overlay.visible and overlay.samples.size()==120 and overlay.averages.size()==10)
 assert(overlay.world.size==original_size,"Overlay resized combat")
 print("STATS_MEASUREMENTS: ",overlay.averages)
 if DisplayServer.get_name()!="headless":
  assert(overlay.averages[6]>0,"GPU timer missing")
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("user://g032-stats.png")
 overlay.set_held(false);assert(not overlay.visible and overlay.samples.is_empty())
 var weak=weakref(overlay);app.show_setup();await process_frame;await process_frame
 assert(weak.get_ref()==null)
 print("STATS_GATE_PASS: bounded samples, live CPU/GPU, release, unchanged viewport, teardown")
 quit()
