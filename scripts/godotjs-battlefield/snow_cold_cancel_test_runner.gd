extends Node
func _ready():call_deferred("run")
func run():
 get_tree().create_timer(90).timeout.connect(func():push_error("COLD_CANCEL_TIMEOUT");get_tree().quit(2))
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 var samples:Array=[]
 for cycle in 6:
  app.launch_encounter();app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await get_tree().process_frame
  await get_tree().create_timer(0.25 if cycle%2==0 else 1.0).timeout
  var snow=app.preview.outdoor_view.snow_system
  if snow.kernel==null or snow.flakes==null:push_error("Snow failed to initialize");get_tree().quit(1);return
  if snow.setup_cached:push_error("Cold cache bypass failed");get_tree().quit(1);return
  var start:=Time.get_ticks_usec()
  app.show_setup();await get_tree().process_frame;await get_tree().process_frame
  var ms:float=(Time.get_ticks_usec()-start)/1000.0
  samples.append(ms);print("COLD_CANCEL cycle=",cycle," exit_ms=",ms)
  if ms>500:push_error("Cold cancellation exceeded 500 ms");get_tree().quit(1);return
  await get_tree().create_timer(0.3).timeout
 var host=get_tree().root.get_node("SnowJS")
 var limit:=Time.get_ticks_msec()+10000
 while int(host.call("active_sessions"))>0 and Time.get_ticks_msec()<limit:await get_tree().process_frame
 if int(host.call("active_sessions"))!=0:push_error("Closed worker retained");get_tree().quit(1);return
 print("COLD_CANCEL_PASS ",JSON.stringify(samples)," ",host.call("lifecycle_counts"));get_tree().quit(0)
