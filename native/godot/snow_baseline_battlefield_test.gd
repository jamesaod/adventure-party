extends SceneTree
var snapshot:PackedByteArray
var received:=false
func _initialize():call_deferred("run")
func capture(owner)->void:
 snapshot=owner.gpu.snapshot() if owner.get("gpu")!=null else owner.rd.texture_get_data(owner.target,0);received=true
func run():
 create_timer(180).timeout.connect(func():push_error("BASELINE_BATTLEFIELD_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter(true);app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var v=app.preview;v.ai.enabled=false;var snow=v.outdoor_view.snow_system
 while not snow.ready_field:await process_frame
 var trial:bool=snow.gpu_trial!=null
 snow.command("depth",2.)
 await create_timer(.3).timeout
 while snow.gpu_trial.busy or not snow.commands.is_empty():await process_frame
 var id:String=v.controller.selected_id;var unit:Dictionary=v.controller.selected()
 v.start_combat()
 var route:Dictionary={}
 for candidate in v.controller.legal_moves().values():
  if candidate.path.size()>=4:route=candidate;break
 assert(not route.is_empty());await v.move_selected(route.p,route.path)
 await create_timer(.3).timeout
 while snow.gpu_trial.busy or not snow.commands.is_empty():await process_frame
 RenderingServer.call_on_render_thread(capture.bind(snow.gpu_trial if trial else snow.gpu_field))
 while not received:await process_frame
 var cuts:=0;var snow_pixels:=0
 for i in range(0,snapshot.size(),4):
  if snapshot[i+3]>0:cuts+=1
  if snapshot[i]>0:snow_pixels+=1
 assert(cuts>0 and snow_pixels>0,"GPU battlefield did not retain snow and tracks")
 print("BASELINE_BATTLEFIELD_TRACK_PASS cuts=",cuts," snow_pixels=",snow_pixels)
 await process_frame
 root.get_texture().get_image().save_png("user://baseline-tracks.png")
 snow.intensity=1.;snow.paused=false
 var start:=Time.get_ticks_usec();var previous:=start;var frames:Array=[];var controls:Array=[];var clicked:=false
 while (Time.get_ticks_usec()-start)/1000000.<30.:
  await process_frame
  var now:=Time.get_ticks_usec();frames.append((now-previous)/1000.);previous=now
  if not clicked and now-start>10000000:
   var begin:=Time.get_ticks_usec();snow.command("depth",.5);controls.append((Time.get_ticks_usec()-begin)/1000.);clicked=true
 await process_frame
 root.get_texture().get_image().save_png("user://baseline-accumulation.png")
 snow.paused=true
 await create_timer(.3).timeout
 var old_depth:float=snow.gpu_trial.stats.baseline_inches;var click_begin:=Time.get_ticks_usec();snow.command("depth",.25)
 while snow.gpu_trial.stats.baseline_inches<old_depth+1.49:await process_frame
 await RenderingServer.frame_post_draw
 var visible_latency:float=(Time.get_ticks_usec()-click_begin)/1000.
 frames.sort();var result={"median_frame_ms":frames[frames.size()/2],"p95_frame_ms":frames[int(frames.size()*.95)],"max_frame_ms":frames[-1],"control_enqueue_ms":controls,"depth_change_presented_ms":visible_latency,"stats":snow.last_stats}
 FileAccess.open("user://baseline-snow-battlefield-result.json" if trial else "user://cpu-snow-battlefield-result.json",FileAccess.WRITE).store_string(JSON.stringify(result,"  "));print("BASELINE_BATTLEFIELD_RESULT " if trial else "CPU_BATTLEFIELD_RESULT ",JSON.stringify(result))
 app.show_setup();await process_frame;await process_frame;root.get_node("EvaluationShutdown").shutdown()
