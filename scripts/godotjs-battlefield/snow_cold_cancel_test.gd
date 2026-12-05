extends SceneTree
func _initialize():call_deferred("run")
func run():
 create_timer(90).timeout.connect(func():push_error("COLD_CANCEL_TIMEOUT");quit(2))
 var app=load("res://app.tscn").instantiate();root.add_child(app);await process_frame
 var samples:Array=[]
 for cycle in 6:
  app.launch_encounter();app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await process_frame
  await create_timer(0.25 if cycle%2==0 else 1.0).timeout
  var snow=app.preview.outdoor_view.snow_system
  if snow.kernel==null or snow.flakes==null:push_error("Snow failed to initialize");quit(1);return
  if snow.setup_cached:push_error("Cold cache bypass failed");quit(1);return
  var start:=Time.get_ticks_usec()
  app.show_setup();await process_frame;await process_frame
  var ms:float=(Time.get_ticks_usec()-start)/1000.0
  samples.append(ms);print("COLD_CANCEL cycle=",cycle," exit_ms=",ms)
  if ms>500:push_error("Cold cancellation exceeded 500 ms");quit(1);return
  await create_timer(0.3).timeout
 var host=root.get_node("SnowJS")
 var limit:=Time.get_ticks_msec()+10000
 while int(host.call("active_sessions"))>0 and Time.get_ticks_msec()<limit:await process_frame
 if int(host.call("active_sessions"))!=0:push_error("Closed worker retained");quit(1);return
 print("COLD_CANCEL_PASS ",JSON.stringify(samples)," ",host.call("lifecycle_counts"));quit(0)
