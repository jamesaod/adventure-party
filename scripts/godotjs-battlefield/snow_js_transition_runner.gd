extends Node
var failed:=false
func check(ok:bool,message:String)->bool:
 if not ok:
  failed=true;push_error("TRANSITION_FAIL "+message);get_tree().quit(1)
 return ok
func _ready():call_deferred("run")
func run():
 get_tree().create_timer(240).timeout.connect(func():push_error("TRANSITION_TIMEOUT");get_tree().quit(2))
 var app=load("res://app.tscn").instantiate();get_tree().root.add_child(app);await get_tree().process_frame
 var host=get_tree().root.get_node("SnowJS")
 var fallback:=OS.get_cmdline_user_args().has("--snow-node-comparison")
 var count:=12 if not fallback else 4
 var samples:Array=[]
 for cycle in count:
  app.launch_encounter();app.preview.ai_enabled=false
  while not app.preview.ready_for_test:await get_tree().process_frame
  app.preview.ai.enabled=false
  var snow=app.preview.outdoor_view.snow_system
  if cycle%3!=0:
   while not snow.ready_field:await get_tree().process_frame
   if not check(snow.last_stats.get("helper_error","")=="","helper initialization"):return
   app.find_child("WeatherSNOW",true,false).value=100
   await get_tree().create_timer(0.8).timeout
   if not check(snow.busy or snow.last_stats.get("flakes",0)>0,"snow activity missing"):return
  var start:=Time.get_ticks_usec()
  app.show_setup();await get_tree().process_frame;await get_tree().process_frame
  if not check(not is_instance_valid(snow),"scene retained snow node"):return
  var exit_ms:float=(Time.get_ticks_usec()-start)/1000.0
  var drain_start:=Time.get_ticks_usec()
  var drain_limit:=Time.get_ticks_msec()+10000
  while int(host.call("active_sessions"))>0 and Time.get_ticks_msec()<drain_limit:await get_tree().process_frame
  if not check(int(host.call("active_sessions"))==0,"JS host retained a closed session"):return
  var worker_drain_ms:float=(Time.get_ticks_usec()-drain_start)/1000.0
  await get_tree().create_timer(0.8).timeout
  var record:Dictionary={"cycle":cycle,"exit_ms":exit_ms,"worker_drain_ms":worker_drain_ms,"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"host":JSON.parse_string(host.call("lifecycle_counts"))}
  samples.append(record);print("TRANSITION_CYCLE ",JSON.stringify(record))
 var counts:Dictionary=JSON.parse_string(host.call("lifecycle_counts"))
 if not check(counts.started==counts.stopped,"worker lifecycle imbalance"):return
 var path:="user://transition-"+("node" if fallback else "embedded")+".json"
 var file:=FileAccess.open(path,FileAccess.WRITE);file.store_string(JSON.stringify(samples,"  "));file.close()
 print("TRANSITION_PASS cycles=",count," fallback=",fallback," packaged=",not OS.has_feature("editor")," counts=",counts)
 get_tree().quit(0)
