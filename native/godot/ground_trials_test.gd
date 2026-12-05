extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false;view.set_process_unhandled_input(false)
 var outdoor=view.outdoor_view;var blocked=outdoor.map_data.blocked.duplicate(true)
 var tree_id=outdoor.get_node("Trees").get_instance_id()
 DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
 var rows:Array=[];var counts:Dictionary={}
 for mode in [0,1,2,3,0,1]:
  var picker=outdoor
  picker.set_ground_profile(mode)
  assert(outdoor.ground_profile==mode)
  var total:=0;var draw_hash:=0
  for chunk in outdoor.get_node("Grass").get_children():
   total+=chunk.multimesh.instance_count
   draw_hash=hash([draw_hash,chunk.multimesh.buffer])
   assert(chunk.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
  if counts.has(mode):assert(counts[mode]==[total,draw_hash],"Trial rebuild is not deterministic")
  counts[mode]=[total,draw_hash]
  assert(total==outdoor.map_data.grass_count if mode==0 else total<outdoor.map_data.grass_count*0.4)
  assert(outdoor.get_node("Trees").get_instance_id()==tree_id and outdoor.map_data.blocked==blocked)
  for zoom in [8.0,37.0,50.0]:
   view.camera.size=zoom
   for i in 30:await process_frame
   var visible:=0
   for chunk in outdoor.get_node("Grass").get_children():visible+=chunk.multimesh.visible_instance_count
   assert(visible>0 and visible<=total)
   var samples:Array[float]=[];var last:=Time.get_ticks_usec()
   for i in 90:
    await process_frame
    if DisplayServer.get_name()!='headless':await RenderingServer.frame_post_draw
    var now:=Time.get_ticks_usec();samples.append((now-last)/1000.0);last=now
   samples.sort()
   rows.append({"profile":mode,"zoom":zoom,"clumps":total,"visible_clumps":visible,"median_ms":samples[45],"p95_ms":samples[85],"setup_ms":outdoor.ground_profile_setup_ms,"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)})
   if DisplayServer.get_name()!='headless':root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../../.local/g063-'+str(mode)+'-'+str(int(zoom))+'.png'))
 assert(not outdoor.set_ground_profile(-1))
 app.show_setup();await process_frame
 var file:=FileAccess.open('res://../../.local/g063-performance.json',FileAccess.WRITE);file.store_string(JSON.stringify(rows,'  '));file.close()
 print('GROUND_TRIAL_PASS: UI switching, deterministic rebuild, original restoration, fixed navigation/trees, zoom budgets, teardown; ',JSON.stringify(rows));quit()
