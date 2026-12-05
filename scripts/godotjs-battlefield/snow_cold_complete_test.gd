extends SceneTree
var samples:Array[float]=[]
var last:=0
func _initialize():call_deferred("run")
func _process(_delta):
 var now:=Time.get_ticks_usec()
 if last>0:samples.append((now-last)/1000.0)
 last=now
 return false
func run():
 create_timer(120).timeout.connect(func():push_error("COLD_COMPLETE_TIMEOUT");quit(1))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var snow=app.preview.outdoor_view.snow_system
 samples.clear();last=Time.get_ticks_usec()
 while not snow.ready_field:await process_frame
 if snow.setup_cached:push_error("Cache used in cold test");quit(1);return
 await RenderingServer.frame_post_draw
 if snow.texture.get_image().get_data()!=snow.kernel.coats:push_error("Cold field CPU GPU mismatch");quit(1);return
 samples.sort()
 print("COLD_COMPLETE_PASS setup_ms=",snow.setup_ms," median_frame_ms=",samples[samples.size()/2]," max_frame_ms=",samples[-1]," eligible=",snow.last_stats.get("eligible",0))
 root.get_node("EvaluationShutdown").shutdown()
