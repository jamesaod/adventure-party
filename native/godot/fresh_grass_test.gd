extends SceneTree
const OUT="user://"
func _initialize():call_deferred("run")
func run():
 root.gui_disable_input=true;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 app.find_child("FreshGrassExample",true,false).pressed.emit()
 var g=app.preview.outdoor_view.get_node("Grass")
 var timeout=Time.get_ticks_msec()+30000
 while not g.gpu.ready:
  if Time.get_ticks_msec()>timeout:push_error("GPU ready timeout: "+g.gpu.error);quit(1);return
  await process_frame
 for i in 100:await process_frame
 RenderingServer.call_on_render_thread(g.gpu.inspect_counts)
 for i in 5:await process_frame
 var count=0
 for n in g.gpu.last_counts:count+=n
 print("FRESH_GPU_DRAW_COUNT ",count)
 assert(count>1000 and count<=331776)
 await RenderingServer.frame_post_draw
 app.preview.get_viewport().get_texture().get_image().save_png(OUT+"fresh-gpu-grass.png")
 var inspection_transform=app.preview.camera.transform
 app.preview.camera.position=Vector3(-15,5,20);app.preview.camera.look_at(Vector3(-15,0,7.7942286));app.preview.camera.size=8
 for i in 50:await process_frame
 await RenderingServer.frame_post_draw
 app.preview.get_viewport().get_texture().get_image().save_png(OUT+"fresh-gpu-grass-low.png")
 app.preview.camera.transform=inspection_transform;app.preview.camera.size=12
 for i in 30:await process_frame
 var times:Array[float]=[];var last=Time.get_ticks_usec()
 for i in 150:
  await process_frame
  var now=Time.get_ticks_usec();times.append((now-last)/1000.0);last=now
 times.sort();print("FRESH_GPU_TIMING median_ms=",times[75]," fps=",1000.0/times[75])
 var saved=app.preview.camera.transform
 app.preview.camera.position.x+=200
 for i in 10:await process_frame
 RenderingServer.call_on_render_thread(g.gpu.inspect_counts)
 for i in 5:await process_frame
 var culled=0
 for n in g.gpu.last_counts:culled+=n
 assert(culled==0,"Offscreen blades were not culled")
 app.preview.camera.transform=saved
 for i in 10:await process_frame
 app.preview.camera.size=35
 for i in 60:await process_frame
 app.preview.outdoor_view.set_grass_construction(0)
 for i in 10:await process_frame
 print("FRESH_GPU_PASS indirect generation, coarse view, restoration")
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()

