extends SceneTree
const OUT="user://"
func _initialize():call_deferred("run")
func run():
 root.gui_disable_input=true;DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 app.preview.ai.enabled=false
 app.find_child("RestoredCoverExample",true,false).pressed.emit()
 var grass=app.preview.outdoor_view.get_node("Grass");var deadline=Time.get_ticks_msec()+180000
 while not grass.setup_complete:
  if Time.get_ticks_msec()>deadline:push_error("Restored cover setup timeout");quit(1);return
  await process_frame
 grass.frozen=true
 var map_image=app.preview.outdoor_view.ground_material.get_shader_parameter("cover_weights").get_image()
 var transitions=0
 for y in range(0,256,4):
  for x in range(0,256,4):
   var w=map_image.get_pixel(x,y)
   assert(absf(w.r+w.g+w.b+w.a-1.0)<0.0001)
   if w.a>0.1 and w.a<0.9:transitions+=1
 assert(transitions>10)
 assert(grass.species.get(4,0)>0 and grass.species.get(5,0)>0 and grass.species.get(6,0)>0)
 print("RESTORED_TRANSITIONS_PASS normalized shared weights; mixed woodland samples=",transitions)
 var viewport=app.preview.get_viewport();var vp=viewport.get_viewport_rid()
 RenderingServer.viewport_set_measure_render_time(vp,true)
 var result:Array=[]
 for mode in [-1,0,1,2,3]:
  grass.visible=mode>=0
  if mode>=0:
   grass.set_detail(0 if mode==3 else mode)
   grass.set_shadows(0 if mode==3 else 1)
  for i in 60:await process_frame
  await RenderingServer.frame_post_draw
  if mode>=0:viewport.get_texture().get_image().save_png(OUT+"restored-cover-%s.png"%mode)
  var frames:Array=[];var gpu:Array=[];var cpu:Array=[];var last=Time.get_ticks_usec()
  for i in 120:
   await process_frame
   var now=Time.get_ticks_usec();frames.append((now-last)/1000.0);last=now
   gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp));cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
  frames.sort();gpu.sort();cpu.sort()
  var row={"detail":mode,"shadow_mode":grass.shadow_mode,"frame_ms":frames[60],"p95_ms":frames[114],"gpu_ms":gpu[60],"cpu_render_ms":cpu[60],"plants":grass.instance_total,"camera_size":app.preview.camera.size}
  result.append(row);print("RESTORED_BENCH ",JSON.stringify(row))
 grass.set_detail(0);grass.set_shadows(1);app.preview.camera.size=6
 for i in 80:await process_frame
 await RenderingServer.frame_post_draw
 viewport.get_texture().get_image().save_png(OUT+"restored-cover-close.png")
 var file=FileAccess.open(OUT+"restored-cover-benchmark.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
 app.preview.outdoor_view.set_grass_construction(0)
 for i in 10:await process_frame
 assert(not app.preview.outdoor_view.ground_material.get_shader_parameter("restored_cover"))
 print("RESTORED_COVER_PASS")
 app.show_setup();await process_frame;root.get_node("EvaluationShutdown").shutdown()
