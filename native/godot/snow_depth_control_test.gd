extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 app.launch_encounter();app.preview.ai_enabled=false
 while not app.preview.ready_for_test:await process_frame
 var view=app.preview;view.ai.enabled=false
 var snow=view.outdoor_view.snow_system
 var deadline:=Time.get_ticks_msec()+120000
 while not snow.ready_field and Time.get_ticks_msec()<deadline:await process_frame
 assert(snow.ready_field,"Initialization timeout")
 snow.paused=true
 while snow.busy:await process_frame
 var before:PackedByteArray=snow.texture.get_image().get_data()
 var expected_revision:int=snow.last_stats.get("depth_revision",0)+3
 var start:=Time.get_ticks_usec()
 snow.command("depth",0.5)
 var latency:float=(Time.get_ticks_usec()-start)/1000.0
 assert(snow.depth_offset==0.5 and snow.commands.size()==1,"Depth edit was not queued")
 assert(latency<16,"Depth control blocked a frame")
 # Mimic an in-flight worker; commands must be immediate and not wait on its mailbox.
 var saved:bool=snow.busy;snow.busy=true
 snow.command("depth",0.5);snow.command("depth",-0.5)
 assert(snow.depth_offset==0.5)
 snow.busy=saved
 var slider=app.find_child("WeatherSNOW",true,false);slider.value=73
 assert(is_equal_approx(snow.intensity,0.73))
 slider.value=0
 await RenderingServer.frame_post_draw
 # Controls return immediately; authoritative coat changes arrive asynchronously.
 var end:=Time.get_ticks_msec()+15000
 while snow.last_stats.get("depth_revision",0)<expected_revision and Time.get_ticks_msec()<end:await process_frame
 print("DEPTH_VISIBLE_RESPONSE_MS ",(Time.get_ticks_usec()-start)/1000.0)
 assert(snow.last_stats.get("depth_revision",0)>=expected_revision,"Depth command timeout")
 assert(is_equal_approx(snow.kernel.depth_offset,snow.depth_offset),"Worker did not apply queued depth edits")
 # Exercise live slider changes during real worker activity, including a manual edit.
 snow.paused=false;slider.value=100
 var samples:Array[float]=[];var last:=Time.get_ticks_usec()
 var until:=Time.get_ticks_msec()+2000;var edits:=0
 while Time.get_ticks_msec()<until:
  await process_frame
  var now:=Time.get_ticks_usec();samples.append((now-last)/1000.0);last=now
  if snow.busy and edits<2:
   slider.value=70+edits;snow.command("depth",0.5);snow.command("depth",-0.5);edits+=1
 assert(edits==2,"Did not exercise controls during active worker")
 samples.sort()
 print("CONTROL_ACTIVE_FRAME_MS median=",samples[samples.size()/2]," p95=",samples[int(samples.size()*0.95)]," max=",samples[-1])
 print("SNOW_DEPTH_CONTROL_PASS latency_ms=",latency," size=",snow.SIZE," worker_ms=",snow.last_stats.worker_ms," apply_ms=",snow.last_stats.apply_ms)
 app.show_setup();await process_frame;await process_frame
 root.get_node("EvaluationShutdown").shutdown()
